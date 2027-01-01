import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"

// Módulos extra del dock / barra dock: discos montados, pila de
// descargas y papelera. Mismo tamaño y hover que un icono de app del
// dock. Nada residente pesado: la papelera revisa su contenido cada
// 30 s solo si está visible, la pila lista Descargas solo al abrirse
// y los discos los sondea MountedDisks con lsblk ligero.
//
// La ventanita flotante sigue el patrón de DockMenu: GlassCard solo
// como fondo hermano (su shader taparía el texto si fuera el padre),
// anclaje según el borde donde vive el dock y aire para la sombra.
Item {
    id: root

    property string kind: "downloads"   // disks | downloads | trash
    property string placement: "bottom"
    property int cellSize: 44
    property int iconSize: 24

    implicitWidth: root.cellSize
    implicitHeight: root.cellSize

    property bool trashFull: false
    property int trashCount: 0
    property string trashSize: ""
    property real trashBytes: 0
    // Límite claro de la papelera para su anillo: 10 GB. No es un
    // tope del sistema, es la referencia visual de llenado; al
    // acercarse, el anillo se pone en color de error.
    readonly property real trashLimitBytes: 10 * 1000 * 1000 * 1000
    readonly property int trashPercent: Math.max(0, Math.min(100,
        Math.round(root.trashBytes * 100 / root.trashLimitBytes)))
    // Disco principal donde vive Descargas, para su anillo.
    property real downloadsDiskSize: 0
    property real downloadsDiskUsed: 0
    property int downloadsPercent: 0
    readonly property int ringPercent: root.kind === "disks"
        ? MountedDisks.fullestPercent
        : root.kind === "trash" ? root.trashPercent
        : root.downloadsPercent
    property var recentFiles: []
    property bool confirmEmpty: false
    // Apertura en espera de datos: la ventanita se abre ya con la
    // lista/conteo cargados y su altura final. Si se abre vacia y
    // crece despues, el PopupWindow anclado abajo se expande hacia
    // abajo y queda recortado tras el dock.
    property bool pendingDownloadsOpen: false
    property bool pendingTrashOpen: false
    property bool pendingDisksOpen: false
    property string ejectError: ""

    readonly property string iconName: root.kind === "trash"
        ? (root.trashFull ? "user-trash-full" : "user-trash")
        : root.kind === "disks"
            ? (MountedDisks.fullest && MountedDisks.fullest.removable
                ? "drive-removable-media" : "drive-harddisk")
            : "folder-download"
    readonly property string tip: root.kind === "trash"
        ? "Papelera · " + (root.trashSize !== "" ? root.trashSize : "0 B")
            + " de 10 GB (" + root.trashPercent
            + "%) · clic derecho: opciones"
        : root.kind === "disks"
            ? (MountedDisks.disks.length === 1
                ? MountedDisks.disks[0].name + " · "
                    + MountedDisks.disks[0].percent
                    + "% usado · clic derecho: opciones"
                : "Discos montados · clic derecho: opciones")
            : "Descargas · disco " + root.downloadsPercent
                + "% usado · clic derecho: recientes"

    // Un solo menú flotante a la vez: se reclama el sitio al hacer
    // clic (antes de cargar datos) para cerrar el menú que hubiera,
    // y cerrar cancela cualquier apertura pendiente.
    function claimMenu() {
        tipPopup.opened = false;
        FloatingMenus.activate(menu);
    }
    function openMenu() {
        root.claimMenu();
        menu.opened = true;
    }
    function closeMenu() {
        root.pendingDownloadsOpen = false;
        root.pendingTrashOpen = false;
        root.pendingDisksOpen = false;
        menu.opened = false;
        FloatingMenus.deactivate(menu);
    }

    function openPath(path) {
        opener.command = ["bash", "-c",
            "setsid xdg-open \"$1\" >/dev/null 2>&1 </dev/null &",
            "bash", path];
        opener.running = true;
    }

    function fileIcon(name) {
        const lower = name.toLowerCase();
        if (/\.(png|jpe?g|gif|webp|svg|bmp|avif)$/.test(lower))
            return "image-x-generic";
        if (/\.(mp4|mkv|webm|mov|avi)$/.test(lower))
            return "video-x-generic";
        if (/\.(mp3|flac|ogg|wav|m4a)$/.test(lower))
            return "audio-x-generic";
        if (/\.pdf$/.test(lower))
            return "application-pdf";
        if (/\.(zip|tar|gz|xz|bz2|7z|rar|zst)$/.test(lower))
            return "package-x-generic";
        if (/\.(iso|img)$/.test(lower))
            return "media-optical";
        if (/\.(txt|md|log)$/.test(lower))
            return "text-x-generic";
        if (!/\./.test(name))
            return "folder";
        return "text-x-generic";
    }

    Process { id: opener }

    // Estado de la papelera: solo mientras el módulo está visible.
    // Cuenta y tamaño salen del mismo pase barato.
    Process {
        id: trashCheck
        command: ["bash", "-c",
            "d=\"$HOME/.local/share/Trash\"; "
            + "n=$(ls -A \"$d/files\" 2>/dev/null | wc -l); "
            + "s=$(du -sh \"$d\" 2>/dev/null | cut -f1); "
            + "b=$(du -sb \"$d\" 2>/dev/null | cut -f1); "
            + "printf '%s|%s|%s' \"$n\" \"$s\" \"$b\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = String(text || "").trim().split("|");
                root.trashCount = parseInt(parts[0]) || 0;
                root.trashSize = parts[1] || "";
                root.trashBytes = Number(parts[2]) || 0;
                root.trashFull = root.trashCount > 0;
                if (root.pendingTrashOpen) {
                    root.pendingTrashOpen = false;
                    root.openMenu();
                }
            }
        }
    }
    Timer {
        interval: 30000
        repeat: true
        running: root.visible && root.kind === "trash"
        triggeredOnStart: true
        onTriggered: trashCheck.running = true
    }

    Process {
        id: trashEmpty
        command: ["gio", "trash", "--empty"]
        onExited: trashCheck.running = true
    }

    // Expulsar/desmontar seguro: gio primero (respeta la sesión) y
    // udisksctl de respaldo. Nunca se prueba sobre discos del sistema
    // porque MountedDisks ni los lista.
    Process {
        id: ejectDisk
        onExited: function(exitCode) {
            root.ejectError = exitCode === 0 ? ""
                : "No se pudo expulsar; puede estar en uso.";
            MountedDisks.refresh();
        }
    }
    function eject(disk) {
        root.ejectError = "";
        ejectDisk.command = ["bash", "-c",
            disk.removable
                ? "gio mount -e \"$1\" 2>/dev/null || gio mount -u \"$1\""
                : "gio mount -u \"$1\" 2>/dev/null"
                    + " || udisksctl unmount -b \"$2\"",
            "bash", disk.mount, disk.device];
        ejectDisk.running = true;
    }
    Connections {
        target: MountedDisks
        function onRefreshed() {
            if (root.pendingDisksOpen) {
                root.pendingDisksOpen = false;
                if (MountedDisks.hasDisks)
                    root.openMenu();
            }
        }
    }

    // Pila de descargas: se lista al abrir, sin vigía residente.
    Process {
        id: listDownloads
        command: ["bash", "-c",
            "ls -t \"$1\" 2>/dev/null | head -8", "bash", Modules.downloadsDir]
        stdout: StdioCollector {
            onStreamFinished: {
                root.recentFiles = String(text || "").split("\n")
                    .filter(s => s !== "");
                if (root.pendingDownloadsOpen) {
                    root.pendingDownloadsOpen = false;
                    root.openMenu();
                }
            }
        }
    }

    // Uso del disco donde vive Descargas, para el anillo del
    // icono. df sobre la propia carpeta: si Descargas está en otro
    // disco, el anillo sigue a ese disco, no a la raíz.
    Process {
        id: downloadsDiskCheck
        command: ["bash", "-c",
            "df -B1 --output=size,used,pcent \"$1\" 2>/dev/null"
            + " | tail -n 1", "bash", Modules.downloadsDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = String(text || "").trim()
                    .split(/\s+/);
                root.downloadsDiskSize = Number(parts[0]) || 0;
                root.downloadsDiskUsed = Number(parts[1]) || 0;
                root.downloadsPercent = Math.max(0, Math.min(100,
                    parseInt(parts[2]) || 0));
            }
        }
    }
    Timer {
        interval: 30000
        repeat: true
        running: root.visible && root.kind === "downloads"
        triggeredOnStart: true
        onTriggered: downloadsDiskCheck.running = true
    }

    // Respaldo: si el listado no responde, abrir igual con lo que haya
    // en vez de dejar el clic sin efecto.
    Timer {
        interval: 900
        running: root.pendingDownloadsOpen || root.pendingTrashOpen
            || root.pendingDisksOpen
        onTriggered: {
            root.pendingDownloadsOpen = false;
            root.pendingTrashOpen = false;
            root.pendingDisksOpen = false;
            root.openMenu();
        }
    }

    // Anillo alrededor del icono en los tres extras: discos usa el
    // disco montado más lleno, descargas el disco principal donde
    // vive la carpeta y papelera su llenado contra el límite de
    // 10 GB. Rojo al acercarse al tope.
    Canvas {
        id: diskRing
        visible: true
        anchors.centerIn: parent
        width: root.cellSize - 6
        height: root.cellSize - 6
        readonly property int percent: root.ringPercent
        readonly property color accent: Theme.m3Primary
        onPercentChanged: requestPaint()
        onAccentChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            const c = width / 2;
            const r = c - 2;
            ctx.lineWidth = 3;
            ctx.lineCap = "round";
            ctx.strokeStyle = Qt.rgba(accent.r, accent.g, accent.b, 0.25);
            ctx.beginPath();
            ctx.arc(c, c, r, 0, Math.PI * 2);
            ctx.stroke();
            if (percent > 0) {
                ctx.strokeStyle = percent >= 90
                    ? Theme.m3Error : accent;
                ctx.beginPath();
                ctx.arc(c, c, r, -Math.PI / 2,
                    -Math.PI / 2 + Math.PI * 2 * percent / 100);
                ctx.stroke();
            }
        }
    }

    IconImage {
        anchors.centerIn: parent
        implicitSize: root.iconSize - 5
        scale: hover.hovered ? 1.07 : 1.0
        Behavior on scale {
            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }
        source: IconResolver.source(root.iconName, "folder")
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: ShellLayout.dockIconTint ? 1.0 : 0.0
            colorizationColor: hover.hovered
                ? Theme.iconTintHover : Theme.iconTintMuted
        }
    }

    HoverHandler { id: hover }

    // Nombre al pasar el puntero, como cualquier icono con tooltip.
    // Retraso ligero: no debe saltar al apenas rozar el icono.
    Timer {
        id: tipTimer
        interval: 900
        onTriggered: {
            if (hover.hovered && !menu.opened)
                tipPopup.opened = true;
        }
    }
    Connections {
        target: hover
        function onHoveredChanged() {
            if (hover.hovered)
                tipTimer.restart();
            else {
                tipTimer.stop();
                tipPopup.opened = false;
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: function(mouse) {
            tipPopup.opened = false;
            if (mouse.button === Qt.RightButton) {
                // Clic derecho: tarjetita flotante en los tres extras.
                // En la papelera son opciones, nunca vaciar de inmediato.
                if (root.kind === "trash") {
                    root.confirmEmpty = false;
                    root.claimMenu();
                    if (menu.opened)
                        root.closeMenu();
                    else {
                        root.pendingTrashOpen = true;
                        trashCheck.running = true;
                    }
                } else if (root.kind === "disks") {
                    root.claimMenu();
                    if (menu.opened)
                        root.closeMenu();
                    else {
                        root.ejectError = "";
                        root.pendingDisksOpen = true;
                        MountedDisks.refresh();
                    }
                } else {
                    root.claimMenu();
                    if (menu.opened)
                        root.closeMenu();
                    else {
                        root.pendingDownloadsOpen = true;
                        listDownloads.running = true;
                    }
                }
                return;
            }
            // Clic izquierdo: abrir directo, como cualquier icono.
            if (menu.opened)
                root.closeMenu();
            if (root.kind === "trash")
                root.openPath("trash:///");
            else if (root.kind === "disks") {
                const disk = MountedDisks.fullest
                    || MountedDisks.disks[0];
                if (disk)
                    root.openPath(disk.mount);
            } else {
                root.openPath(Modules.downloadsDir);
            }
        }
    }

    // Anclaje compartido de las ventanitas: crece hacia el interior
    // según el borde donde viva el dock / barra dock.
    component AnchoredPopup: PopupWindow {
        property bool opened: false
        readonly property bool atTop: root.placement === "top"
        readonly property bool atLeft: root.placement === "left"
        readonly property bool atRight: root.placement === "right"
        readonly property bool side: atLeft || atRight
        readonly property int bleed: 14
        readonly property int gap: 16
        readonly property int anchorInset: bleed - gap
        readonly property int sideAlignInset: bleed - 6

        visible: opened
        color: "transparent"
        grabFocus: true
        anchor.item: root
        anchor.edges: atTop
            ? Edges.Top
            : side
                ? (atLeft ? (Edges.Left | Edges.Top) : (Edges.Right | Edges.Top))
                : Edges.Bottom
        anchor.gravity: atTop
            ? Edges.Bottom
            : side
                ? (atLeft ? (Edges.Right | Edges.Bottom) : (Edges.Left | Edges.Bottom))
                : Edges.Top
        anchor.adjustment: side
            ? PopupAdjustment.SlideY
            : PopupAdjustment.SlideX
        anchor.rect.x: (side
            ? (atLeft ? root.width - anchorInset : anchorInset)
            : root.width / 2) - ShellLayout.popupAnchorOffsetX(screen)
        anchor.rect.y: (side
            ? -sideAlignInset
            : (atTop ? root.height - anchorInset : anchorInset))
            - ShellLayout.popupAnchorOffsetY(screen)
        anchor.rect.width: 1
        anchor.rect.height: 1
        onClosed: opened = false
    }

    AnchoredPopup {
        id: tipPopup
        grabFocus: false
        implicitWidth: tipText.implicitWidth + 28 + bleed * 2
        implicitHeight: 30 + bleed * 2

        Item {
            anchors.fill: parent
            GlassCard {
                x: tipPopup.bleed
                y: tipPopup.bleed
                width: tipText.implicitWidth + 28
                height: 30
                radius: ShellLayout.retroRadius(10)
                fill: Theme.surface
            }
            Text {
                id: tipText
                x: tipPopup.bleed + 14
                y: tipPopup.bleed
                height: 30
                verticalAlignment: Text.AlignVCenter
                text: root.tip
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 12
            }
        }
    }

    AnchoredPopup {
        id: menu
        implicitWidth: (root.kind === "disks" ? 308 : 280) + bleed * 2
        implicitHeight: menuBody.height + bleed * 2
        mask: Region { item: menuBody }
        onOpenedChanged: {
            if (!opened) {
                root.confirmEmpty = false;
                FloatingMenus.deactivate(menu);
            }
        }
        // close() para la exclusión mutua: FloatingMenus lo llama al
        // abrirse otro menú.
        function close() { root.closeMenu(); }

        Shortcut {
            sequence: "Escape"
            enabled: menu.opened
            onActivated: root.closeMenu()
        }

        Item {
            id: menuBody
            x: menu.bleed
            y: menu.bleed
            width: root.kind === "disks" ? 308 : 280
            height: menuColumn.implicitHeight + 20

            GlassCard {
                anchors.fill: parent
                radius: Theme.radius
                fill: Theme.surface
            }

            Column {
                id: menuColumn
                anchors {
                    left: parent.left; right: parent.right
                    top: parent.top; margins: 10
                }
                spacing: 2

                Text {
                    text: root.kind === "trash"
                        ? "Papelera"
                        : root.kind === "disks"
                            ? "Discos montados"
                            : "Descargas recientes"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                Text {
                    visible: root.kind === "disks"
                    text: MountedDisks.disks.length === 1
                        ? "1 dispositivo"
                        : MountedDisks.disks.length + " dispositivos"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                }
                Text {
                    visible: root.kind === "trash"
                    text: root.trashCount === 0
                        ? "Está vacía · límite 10 GB"
                        : root.trashCount
                            + (root.trashCount === 1 ? " elemento" : " elementos")
                            + (root.trashSize !== "" ? " · " + root.trashSize : "")
                            + " de 10 GB (" + root.trashPercent + "%)"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                }
                Text {
                    visible: root.kind === "downloads"
                        && root.downloadsDiskSize > 0
                    text: "Disco: "
                        + MountedDisks.formatBytes(root.downloadsDiskUsed)
                        + " de "
                        + MountedDisks.formatBytes(root.downloadsDiskSize)
                        + " · " + root.downloadsPercent + "% usado"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                }

                // Discos montados: clic abre, botón expulsa/desmonta.
                Repeater {
                    model: root.kind === "disks" ? MountedDisks.disks : []
                    delegate: Rectangle {
                        required property var modelData
                        width: menuColumn.width
                        height: 56
                        radius: ShellLayout.retroRadius(8)
                        color: diskHover.hovered ? Theme.chipHover : "transparent"
                        IconImage {
                            anchors {
                                left: parent.left; leftMargin: 6
                                verticalCenter: parent.verticalCenter
                            }
                            implicitSize: 24
                            source: IconResolver.source(
                                modelData.removable
                                    ? "drive-removable-media"
                                    : "drive-harddisk",
                                "drive-harddisk")
                        }
                        Text {
                            anchors {
                                left: parent.left; right: ejectButton.left
                                top: parent.top; topMargin: 7
                                leftMargin: 38; rightMargin: 6
                            }
                            text: modelData.name
                            elide: Text.ElideRight
                            color: Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        Text {
                            anchors {
                                left: parent.left; right: ejectButton.left
                                top: parent.top; topMargin: 25
                                leftMargin: 38; rightMargin: 6
                            }
                            text: MountedDisks.formatBytes(modelData.used)
                                + " de "
                                + MountedDisks.formatBytes(modelData.size)
                                + " · " + modelData.percent + "%"
                            elide: Text.ElideRight
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 11
                        }
                        Rectangle {
                            anchors {
                                left: parent.left; right: ejectButton.left
                                bottom: parent.bottom; bottomMargin: 7
                                leftMargin: 38; rightMargin: 6
                            }
                            height: 4
                            radius: 2
                            color: Theme.chip
                            Rectangle {
                                width: parent.width
                                    * Math.max(0, Math.min(100,
                                        modelData.percent)) / 100
                                height: parent.height
                                radius: parent.radius
                                color: modelData.percent >= 90
                                    ? Theme.m3Error : Theme.m3Primary
                            }
                        }
                        HoverHandler { id: diskHover }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                root.openPath(modelData.mount);
                                root.closeMenu();
                            }
                        }
                        Rectangle {
                            id: ejectButton
                            anchors {
                                right: parent.right; rightMargin: 4
                                verticalCenter: parent.verticalCenter
                            }
                            width: 64
                            height: 30
                            radius: ShellLayout.retroRadius(8)
                            color: ejectHover.hovered
                                ? Theme.chip : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: modelData.removable
                                    ? "Expulsar" : "Desmontar"
                                color: Theme.m3Primary
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                            HoverHandler { id: ejectHover }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: root.eject(modelData)
                            }
                        }
                    }
                }
                Text {
                    visible: root.kind === "disks"
                        && root.ejectError !== ""
                    width: menuColumn.width
                    wrapMode: Text.WordWrap
                    text: root.ejectError
                    color: Theme.m3Error
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                }

                // Archivos recientes de la pila de descargas.
                Repeater {
                    model: root.kind === "downloads" ? root.recentFiles : []
                    delegate: Rectangle {
                        required property string modelData
                        width: menuColumn.width
                        height: 32
                        radius: ShellLayout.retroRadius(8)
                        color: fileHover.hovered ? Theme.chipHover : "transparent"
                        IconImage {
                            anchors {
                                left: parent.left; leftMargin: 6
                                verticalCenter: parent.verticalCenter
                            }
                            implicitSize: 20
                            source: IconResolver.source(
                                root.fileIcon(modelData), "text-x-generic")
                        }
                        Text {
                            anchors {
                                left: parent.left; right: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: 34; rightMargin: 8
                            }
                            text: modelData
                            elide: Text.ElideMiddle
                            color: Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 12
                        }
                        HoverHandler { id: fileHover }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                root.openPath(
                                    Modules.downloadsDir + "/" + modelData);
                                root.closeMenu();
                            }
                        }
                    }
                }
                Text {
                    visible: root.kind === "downloads"
                        && root.recentFiles.length === 0
                    text: "Sin descargas todavía"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                }

                // Opciones de la papelera.
                Rectangle {
                    visible: root.kind === "trash" && !root.confirmEmpty
                    width: menuColumn.width
                    height: 32
                    radius: ShellLayout.retroRadius(8)
                    color: openTrashHover.hovered
                        ? Theme.chipHover : "transparent"
                    Text {
                        anchors {
                            left: parent.left; leftMargin: 8
                            verticalCenter: parent.verticalCenter
                        }
                        text: "Abrir papelera"
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 12
                    }
                    HoverHandler { id: openTrashHover }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            root.openPath("trash:///");
                            root.closeMenu();
                        }
                    }
                }
                Rectangle {
                    visible: root.kind === "trash" && !root.confirmEmpty
                        && root.trashCount > 0
                    width: menuColumn.width
                    height: 32
                    radius: ShellLayout.retroRadius(8)
                    color: emptyHover.hovered ? Theme.chipHover : "transparent"
                    Text {
                        anchors {
                            left: parent.left; leftMargin: 8
                            verticalCenter: parent.verticalCenter
                        }
                        text: "Vaciar papelera…"
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 12
                    }
                    HoverHandler { id: emptyHover }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.confirmEmpty = true
                    }
                }
                // Confirmación dentro de la misma ventanita.
                Text {
                    visible: root.kind === "trash" && root.confirmEmpty
                    width: menuColumn.width
                    wrapMode: Text.WordWrap
                    text: "¿Vaciar la papelera? Se borran "
                        + root.trashCount
                        + (root.trashCount === 1 ? " elemento" : " elementos")
                        + " para siempre."
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                }
                Row {
                    visible: root.kind === "trash" && root.confirmEmpty
                    spacing: 8
                    Rectangle {
                        width: (menuColumn.width - 8) / 2
                        height: 32
                        radius: ShellLayout.retroRadius(8)
                        color: cancelHover.hovered
                            ? Theme.chipHover : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "Cancelar"
                            color: Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 12
                        }
                        HoverHandler { id: cancelHover }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.confirmEmpty = false
                        }
                    }
                    Rectangle {
                        width: (menuColumn.width - 8) / 2
                        height: 32
                        radius: ShellLayout.retroRadius(8)
                        color: Theme.m3Primary
                        Text {
                            anchors.centerIn: parent
                            text: "Vaciar"
                            color: Theme.m3OnPrimary
                            font.family: Theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                trashEmpty.running = true;
                                root.closeMenu();
                            }
                        }
                    }
                }

                Rectangle {
                    visible: root.kind === "downloads"
                    width: menuColumn.width
                    height: 32
                    radius: ShellLayout.retroRadius(8)
                    color: openHover.hovered ? Theme.chipHover : "transparent"
                    Text {
                        anchors.centerIn: parent
                        text: "Abrir carpeta de Descargas"
                        color: Theme.m3Primary
                        font.family: Theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    HoverHandler { id: openHover }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            root.openPath(Modules.downloadsDir);
                            root.closeMenu();
                        }
                    }
                }
            }
        }
    }
}

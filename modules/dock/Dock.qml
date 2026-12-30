import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../../theme"
import "../../components"
import "../icons"
import "../bar"
import "DockEntries.js" as DockEntries
import "DockSmartHide.js" as DockSmartHide

PanelWindow {
    id: dock

    required property var modelData
    property string activeAppId: ""
    property var windowAppIds: []
    property var trayMenuState: null
    property var secondMenuState: null

    // Script que resuelve el .desktop y lo lanza. Vive en el módulo de la
    // segunda barra, pero sirve a todos: el dock lo usa para abrir las apps
    // ancladas que no traen comando resuelto.
    // Qt.resolvedUrl devuelve una URL (file:///...), y execDetached necesita
    // una ruta real: con la URL el proceso no arranca y el fallo es silencioso.
    readonly property string openAppScript: decodeURIComponent(
        String(Qt.resolvedUrl("../secondmenu/openapp.sh")).replace(/^file:\/\//, ""))

    // Abre el menú secundario directamente en la categoría Música (o lo
    // cierra si ya estaba abierto en esa misma categoría).
    function openMusicMenu() {
        if (!dock.secondMenuState)
            return;
        if (dock.secondMenuState.opened
                && dock.secondMenuState.category === "musica") {
            dock.secondMenuState.close();
            return;
        }
        dock.secondMenuState.open(dock.screen, "musica");
    }

    // Arranque de fábrica. El estado real vive en ~/.config/caparazon/dock.json
    // y esta lista sólo se usa cuando ese archivo todavía no existe.
    readonly property var defaultPinnedApps: [
        {
            key: "zen",
            name: "Zen Browser",
            entryId: "app.zen_browser.zen.desktop",
            icon: "app.zen_browser.zen",
            matches: ["app.zen_browser.zen", "zen"],
            command: ["flatpak", "run", "app.zen_browser.zen"],
            newCommand: ["flatpak", "run", "app.zen_browser.zen", "--blank-window"],
            pinned: true
        },
        {
            key: "steam",
            name: "Steam",
            entryId: "steam.desktop",
            icon: "steam",
            matches: ["steam"],
            command: ["steam"],
            newCommand: ["steam"],
            pinned: true
        },
        {
            key: "dolphin",
            name: "Dolphin",
            entryId: "org.kde.dolphin.desktop",
            icon: "org.kde.dolphin",
            matches: ["org.kde.dolphin", "dolphin"],
            command: ["dolphin"],
            newCommand: ["dolphin"],
            pinned: true
        },
        {
            key: "limusic",
            name: "limusic",
            entryId: "limusic.desktop",
            icon: "limusic-app",
            matches: ["limusic", "limusic-app"],
            command: ["limusic-app"],
            newCommand: ["limusic-app"],
            pinned: true
        },
        {
            key: "waydroid",
            name: "Waydroid",
            entryId: "Waydroid.desktop",
            icon: "waydroid",
            matches: ["waydroid"],
            command: ["waydroid", "first-launch"],
            newCommand: ["waydroid", "first-launch"],
            pinned: true
        }
    ]

    readonly property string configHome: {
        const xdg = Quickshell.env("XDG_CONFIG_HOME");
        return (xdg && xdg.length > 0) ? xdg : Quickshell.env("HOME") + "/.config";
    }
    readonly property string pinsPath: configHome + "/caparazon/dock.json"

    FileView {
        id: pinsFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: dock.pinsPath
        watchChanges: true
        atomicWrites: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: pinsAdapter
            property var pinned: dock.defaultPinnedApps
            property bool dockPinned: false
        }
    }

    // Cuando Quickshell termina de escanear los .desktop (o se instala uno
    // nuevo mientras la shell está activa), las búsquedas en caché pueden
    // haberse quedado vacías: se borran para que se resuelvan de nuevo.
    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            dock.appEntryCache = {};
        }
    }

    readonly property var pinnedApps: pinsAdapter.pinned || []
    property var appEntryCache: ({})

    // Apps con ventanas abiertas que no están ancladas. Se agrupan por
    // appId para que varias ventanas de la misma app ocupen un solo icono.
    readonly property var runningApps: {
        const ids = dock.windowAppIds || [];
        const seen = ({});
        const result = [];

        for (let i = 0; i < ids.length; ++i) {
            const raw = String(ids[i] || "");
            const id = normalizeId(raw);
            if (!id || seen[id])
                continue;

            let isPinned = false;
            for (let j = 0; j < dock.pinnedApps.length; ++j) {
                if (matchesApp(dock.pinnedApps[j], raw)) {
                    isPinned = true;
                    break;
                }
            }
            if (isPinned)
                continue;

            const entry = desktopEntryForAppId(raw);
            seen[id] = true;
            result.push({
                key: "running:" + id,
                name: entry && entry.name ? entry.name : displayName(raw),
                entryId: entry ? entry.id + ".desktop" : id + ".desktop",
                icon: entry && entry.icon ? entry.icon : raw,
                iconCandidates: DockEntries.iconCandidates(entry, raw),
                focusId: id,
                matches: [raw],
                command: [],
                newCommand: [],
                pinned: false
            });
        }

        return result;
    }

    readonly property var dockApps: dock.pinnedApps.concat(dock.runningApps)

    Process {
        id: windowActionProcess
        running: false
        property string target: ""
        property string active: ""

        // caparazon-wm decide kwin (script KWinWindowAction) o niri (focus-window).
        command: [
            "caparazon-wm", "window-action",
            windowActionProcess.active,
            windowActionProcess.target
        ]
    }

    // Largo del contenido por su eje: la fila de siempre o la columna nueva.
    // En horizontal se usa el ancho real de la tarjeta de música, no su
    // implícito: al crecer al hover, el cristal la acompaña fotograma a
    // fotograma en vez de saltar al tamaño final.
    readonly property int contentLength: dock.vertical
        ? dockColumn.implicitHeight
        : dockRow.implicitWidth - (musicWidget.visible
            ? musicWidget.implicitWidth - musicWidget.width : 0)

    // En columna, el contenido sin los botones desplegados: el cristal se
    // calcula con esto para que su borde superior no se mueva al desplegar (si
    // se moviera, el puntero perdería la carátula y el despliegue parpadearía).
    readonly property int restContent: dock.vertical
        ? dockColumn.implicitHeight - (musicTile.visible
            ? musicTile.height - musicTile.cardHeight : 0)
        : 0
    // Padding que el cristal añade al contenido a lo largo del filo:
    // Caparazón usa el clásico 2*padH+16; Cápsula acerca los extremos con
    // Theme.dockPadCapsule por lado, porque el rectángulo redondeado
    // muestra el aire que el labio cóncavo disimulaba.
    readonly property int contentPad: dock.capsule
        ? 2 * Theme.dockPadCapsule : 2 * Theme.padH + 16

    readonly property int collapsedLength: Math.max(308,
        dock.restContent + dock.contentPad)

    readonly property int targetWidth: Math.max(
        dock.vertical
            ? dock.collapsedLength + (dock.contentLength - dock.restContent)
            : 308,
        dock.contentLength + dock.contentPad)
    property int dockWidth: 308

    // Al cambiar el contenido, el dock se pasa un poco del ancho objetivo
    // y vuelve a su tamaño final con un rebote corto.
    property bool widthReady: false

    SequentialAnimation {
        id: widthBounce

        NumberAnimation {
            id: widthBounceOut
            target: dock
            property: "dockWidth"
            duration: 130
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            id: widthBounceBack
            target: dock
            property: "dockWidth"
            duration: 190
            easing.type: Easing.OutCubic
        }
    }

    // Mientras la tarjeta de música crece o se encoge, el cristal sigue
    // al contenido tal cual: el rebote de siempre desincronizaría las dos
    // animaciones y se vería tembloroso.
    property bool musicAnimating: false

    Timer {
        id: musicAnimSettle
        interval: 300
        onTriggered: dock.musicAnimating = false
    }

    Connections {
        target: musicWidget
        function onHoveringChanged() {
            dock.musicAnimating = true;
            musicAnimSettle.restart();
        }
    }

    onTargetWidthChanged: {
        if (!widthReady || dock.musicAnimating) {
            widthBounce.stop();
            dockWidth = targetWidth;
            return;
        }
        animateDockWidth(targetWidth);
    }
    readonly property int bottomGap: 0

    // Borde al que se pega el dock: "bottom" (por defecto), "top", "left"
    // o "right". Con los laterales el dock pasa a columna vertical y tanto el
    // escondite como el borde caliente, la sombra y la forma giran 90°.
    property string position: "bottom"
    readonly property bool atTop: dock.position === "top"
    readonly property bool atBottom: dock.position === "bottom"
    readonly property bool atLeft: dock.position === "left"
    readonly property bool atRight: dock.position === "right"
    readonly property bool vertical: dock.atLeft || dock.atRight
    // Estilo Cápsula: rectángulo redondeado común con la barra. El aire
    // respecto al filo es opcional y se elige por separado para el dock.
    readonly property bool capsule: ShellLayout.shellCapsule
    // Islas: música y apps en capsulitas separadas.
    readonly property bool islands: ShellLayout.shellIslands
    // Módulos del dock (categoría Módulos).
    readonly property bool modMusic: (Modules.revision, Modules.enabled("dock", "music"))
    // Música realmente en pantalla: módulo encendido y reproductor. Sin
    // esto, su isla y su hueco quedaban como fantasma y partían el dock.
    readonly property bool musicShown: dock.modMusic && musicWidget.hasPlayer
    readonly property bool modApps: (Modules.revision, Modules.enabled("dock", "apps"))
    readonly property var extraModules: {
        const rev = Modules.revision;
        const disksRev = MountedDisks.revision;
        return ["disks", "downloads", "trash"]
            .filter(id => Modules.enabled("dock", id)
                && (id !== "disks" || MountedDisks.hasDisks))
            .sort((a, b) => Modules.rank("dock", a) - Modules.rank("dock", b));
    }
    readonly property int extraCount: dock.extraModules.length
    // Celda de 44 y separación de 6, igual que las apps.
    readonly property int extraLength: dock.extraCount > 0
        ? dock.extraCount * 44 + (dock.extraCount - 1) * 6 : 0
    // Distancia la elige el usuario (5, 10 o 15 px) por elemento. Sólo
    // Cápsula y Retro pueden despegarse del filo (Caparazón siempre nace
    // pegada).
    readonly property int capsuleGap: ShellLayout.shellCapsule
        && !ShellLayout.dockAttachedToEdge ? ShellLayout.dockFloatingGap : 0
    // Extensión del frame a lo largo del filo más allá de dockWidth. En
    // Cápsula no hay extensión: el ancho interno del dock ya lleva el aire
    // de los extremos (Theme.dockPadCapsule) y el cristal queda justo en
    // dockWidth, pegado a los iconos como en la barra.
    readonly property int lengthPad: dock.capsule ? 0 : Theme.shadowPad

    // El puntero está sobre el dock o sobre su franja sensible.
    property bool pointerOnDock: false

    readonly property bool dockPinned: pinsAdapter.dockPinned === true

    // Con un menú abierto el dock no se esconde, aunque el ratón salga de él.
    readonly property bool menuOpen: appMenu.opened || FloatingMenus.active !== null || secondMenuState.opened

    // En columna los controles ya no despliegan la tarjeta hacia abajo:
    // salen en un popup hacia el interior, con el fondo de la carátula.
    // La gracia cubre el hueco entre la tarjeta y el popup.
    readonly property bool musicPopupOpen: dock.vertical
        && musicTile.hasPlayer
        && (musicTile.hovering || musicPopup.hovered || musicPopupGrace.running)

    Timer {
        id: musicPopupGrace
        interval: 160
        repeat: false
    }

    Connections {
        target: musicTile
        function onHoveringChanged() {
            if (musicTile.hovering || musicPopup.hovered)
                musicPopupGrace.stop();
            else if (dock.vertical)
                musicPopupGrace.restart();
        }
    }

    Connections {
        target: musicPopup
        function onHoveredChanged() {
            if (musicTile.hovering || musicPopup.hovered)
                musicPopupGrace.stop();
            else if (dock.vertical)
                musicPopupGrace.restart();
        }
    }

    // Al cerrar el menú el ratón ya no está sobre el dock: sin esta pauta
    // quedaba revelado para siempre, así que se rearranca la gracia.
    onMenuOpenChanged: {
        if (!menuOpen && !pointerOnDock)
            hideGrace.restart();
    }

    readonly property string smartState: DockSmartHide.stateFor(dock.dockPinned, dock.pointerOnDock)

    // Medidas que usa la librería de estados.
    readonly property var metrics: ({
        surfaceWidth: dock.width,
        surfaceHeight: dock.height,
        // Largo a lo largo del borde y grosor hacia dentro: la librería ya
        // razona en estos términos para los cuatro bordes.
        dockLength: dock.dockWidth,
        dockThickness: Theme.dockHeight,
        shadowPad: Theme.shadowPad,
        hotEdge: Theme.dockHotEdge,
        bottomGap: dock.bottomGap,
        floatGap: dock.capsuleGap,
        position: dock.position
    })

    // Horizontal: la ventana cruza toda la pantalla y sólo ocupa el grosor.
    // Vertical: al revés, ocupa el grosor de ancho y cruza toda la altura.
    anchors {
        top: dock.atTop || dock.vertical
        bottom: dock.atBottom || dock.vertical
        left: dock.atLeft || !dock.vertical
        right: dock.atRight || !dock.vertical
    }

    margins {
        top: dock.atTop ? dock.bottomGap : 0
        bottom: dock.atBottom ? dock.bottomGap : 0
        left: dock.atLeft ? dock.bottomGap : 0
        right: dock.atRight ? dock.bottomGap : 0
    }

    implicitWidth: Theme.dockHeight + Theme.shadowPad + dock.capsuleGap
    implicitHeight: Theme.dockHeight + Theme.shadowPad + dock.capsuleGap
    visible: !GameMode.fullscreen
    exclusiveZone: GameMode.fullscreen ? 0
        : DockSmartHide.exclusiveZone(dock.dockPinned, dock.metrics)
    color: "transparent"

    mask: Region { item: hitArea }


    Item {
        id: hitArea
        readonly property var rect: DockSmartHide.maskRect(dock.smartState, dock.metrics)
        x: rect.x
        y: rect.y
        width: rect.width
        height: rect.height
    }

    // El ratón al borde inferior devuelve el dock y, mientras esté encima,
    // lo mantiene revelado. El handler vive en la raíz de la ventana y no
    // dentro de hitArea porque es pasivo: los MouseArea de los iconos de
    // apps y de los botones multimedia se quedan con el hover, y un handler
    // hermano de hitArea dejaría de verlo y escondería el dock en pleno uso.
    HoverHandler {
        onHoveredChanged: {
            if (hovered) {
                hideGrace.stop();
                dock.pointerOnDock = true;
            } else {
                if (!dock.menuOpen) {
                    hideGrace.restart();
                }
            }
        }
    }

    // Margen antes de volver a apartar el dock: si el ratón va hacia la
    // barra, no debe esconderse por el camino.
    Timer {
        id: hideGrace
        interval: Theme.dockHideGrace
        onTriggered: if (!dock.menuOpen) dock.pointerOnDock = false
    }

    DockMenu {
        id: appMenu
        menuState: dock.trayMenuState
        // La burbuja se abre hacia dentro de la pantalla desde el borde
        // donde esté el dock.
        placement: dock.position

        onPinRequested: dock.pinApp(appMenu.app)
        onUnpinRequested: dock.unpinApp(appMenu.app)
        onNewWindowRequested: dock.launch(appMenu.app, true)
    }

    property real reveal: 0
    // Modo Marea: el repliegue durante el cambio de borde reutiliza la
    // animación de entrada del dock. El ancho no se toca: lo deriva siempre
    // el propio dock de su contenido (targetWidth).
    Connections {
        target: ShellLayout

        function onMareaSwitchingChanged() {
            dock.reveal = ShellLayout.mareaSwitching ? 0 : 1;
        }

        function onDockSwitchingChanged() {
            dock.reveal = ShellLayout.dockSwitching ? 0 : 1;
        }
    }

    Component.onCompleted: {
        widthReady = true;
        dockWidth = targetWidth;
        reveal = 1;
    }

    Behavior on reveal {
        NumberAnimation {
            duration: ShellLayout.mareaSwitching || ShellLayout.dockSwitching
                ? Theme.dur : 460
            easing.type: Easing.OutCubic
        }
    }

    Item {
        id: frame
        readonly property int thickness: Theme.dockHeight + Theme.shadowPad
        readonly property int hideOffset:
            DockSmartHide.dockOffset(dock.smartState, dock.metrics)
        readonly property int edgeGap: dock.capsuleGap

        // Horizontal: centrado a lo ancho y pegado al filo superior o inferior.
        // Vertical: centrado a lo alto y el grosor crece desde el filo lateral.
        // En Cápsula flotante el frame se separa del filo por edgeGap.
        x: dock.vertical
            ? (dock.atLeft
                ? frame.edgeGap - hideOffset
                : parent.width - frame.edgeGap - width + hideOffset)
            : Math.round((parent.width - width) / 2)
        // En columna el alto crece con el despliegue: el borde superior se
        // ancla al largo plegado para que la carátula no se mueva.
        y: dock.vertical
            ? Math.round((parent.height
                - (dock.collapsedLength + 2 * dock.lengthPad)) / 2)
            : (dock.atTop
                ? frame.edgeGap - hideOffset
                : parent.height - frame.edgeGap - height + hideOffset)
        width: dock.vertical
            ? dock.reveal * thickness
            : dock.dockWidth + 2 * dock.lengthPad
        height: dock.vertical
            ? dock.dockWidth + 2 * dock.lengthPad
            : dock.reveal * thickness
        clip: true
        opacity: dock.smartState === "hidden" ? 0 : (0.25 + 0.75 * dock.reveal)

        Behavior on x {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }

        Behavior on y {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }

        Behavior on opacity {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }

        component DockPath: ShapePath {
            required property real len
            required property real thick
            readonly property int rt: Theme.radius
            readonly property int rb: Theme.radiusTop
            readonly property int rc: Theme.capsuleRadius
            readonly property bool capsule: ShellLayout.shellCapsule
            // Largo y grosor en el espacio del trazado (filo abajo).

            // El trazado se dibuja siempre con el filo abajo: Caparazón
            // lleva el labio cóncavo y Cápsula un rectángulo redondeado
            // común. Llevarlo al borde pedido es mapear cada punto:
            // arriba es un espejo (invierte los arcos), a los lados un
            // giro de 90° que conserva su sentido de recorrido.
            function px(x, y) {
                if (dock.atLeft)
                    return thick - y;
                if (dock.atRight)
                    return y;
                return x;
            }
            function py(x, y) {
                if (dock.atLeft)
                    return x;
                if (dock.atRight)
                    return len - x;
                if (dock.atTop)
                    return thick - y;
                return y;
            }
            function inverse(value) {
                if (!dock.atTop)
                    return value;
                return value === PathArc.Clockwise
                    ? PathArc.Counterclockwise : PathArc.Clockwise;
            }

            // Borde del filo: en Caparazón el cuerpo se abre hacia el
            // borde con sus dos arcos cóncavos; en Cápsula las cuatro
            // esquinas son convexas y cierran el rectángulo redondeado.
            startX: px(capsule ? rc : 0,
                thick)
            startY: py(capsule ? rc : 0,
                thick)

            PathLine {
                x: px(
                    capsule ? len - rc
                        : len,
                    thick)
                y: py(
                    capsule ? len - rc
                        : len,
                    thick)
            }

            PathArc {
                x: px(
                    capsule ? len
                        : len - rb,
                    capsule ? thick - rc
                        : thick - rb)
                y: py(
                    capsule ? len
                        : len - rb,
                    capsule ? thick - rc
                        : thick - rb)
                radiusX: capsule ? rc : rb
                radiusY: capsule ? rc : rb
                direction: inverse(capsule
                    ? PathArc.Counterclockwise : PathArc.Clockwise)
                useLargeArc: false
            }

            PathLine {
                x: px(
                    capsule ? len
                        : len - rb,
                    capsule ? rc : rt)
                y: py(
                    capsule ? len
                        : len - rb,
                    capsule ? rc : rt)
            }

            PathArc {
                x: px(
                    capsule
                        ? len - rc
                        : len - rb - rt,
                    0)
                y: py(
                    capsule
                        ? len - rc
                        : len - rb - rt,
                    0)
                radiusX: capsule ? rc : rt
                radiusY: capsule ? rc : rt
                direction: inverse(PathArc.Counterclockwise)
                useLargeArc: false
            }

            PathLine {
                x: px(
                    capsule ? rc
                        : rb + rt,
                    0)
                y: py(
                    capsule ? rc
                        : rb + rt,
                    0)
            }

            PathArc {
                x: px(
                    capsule ? 0 : rb,
                    capsule ? rc : rt)
                y: py(
                    capsule ? 0 : rb,
                    capsule ? rc : rt)
                radiusX: capsule ? rc : rt
                radiusY: capsule ? rc : rt
                direction: inverse(PathArc.Counterclockwise)
                useLargeArc: false
            }

            PathLine {
                x: px(
                    capsule ? 0 : rb,
                    capsule ? thick - rc
                        : thick - rb)
                y: py(
                    capsule ? 0 : rb,
                    capsule ? thick - rc
                        : thick - rb)
            }

            PathArc {
                x: px(
                    capsule ? rc : 0,
                    thick)
                y: py(
                    capsule ? rc : 0,
                    thick)
                radiusX: capsule ? rc : rb
                radiusY: capsule ? rc : rb
                direction: inverse(capsule
                    ? PathArc.Counterclockwise : PathArc.Clockwise)
                useLargeArc: false
            }
        }

        // Igual que en la barra: el MultiEffect que apunta a la silueta
        // comparte su textura y la reduce; en Liquid Glass no hay sombra
        // exterior (dejaba un halo oscuro) y este Loader ni siquiera
        // instancia el efecto.
        Loader {
            id: elevation
            active: !Theme.liquidGlass && !Theme.comic && !GameMode.active && !dock.islands
            x: glass.x
            y: glass.y
            width: glass.width
            height: glass.height

            sourceComponent: Component {
                MultiEffect {
                    anchors.fill: parent
                    source: glass
                    blurMax: 32
                    shadowEnabled: true
                    shadowColor: Theme.shadowColor
                    shadowOpacity: Theme.comic ? 0.55
                        : Theme.shadowOpacity
                    shadowBlur: Theme.comic ? 0.05
                        : Theme.shadowBlur
                    // La sombra cae siempre hacia dentro: hacia arriba con el
                    // dock abajo, hacia abajo arriba y hacia dentro en los
                    // laterales.
                    shadowHorizontalOffset: dock.atLeft
                        ? Theme.shadowOffsetY
                        : (dock.atRight ? -Theme.shadowOffsetY : 0)
                    shadowVerticalOffset: dock.atTop
                        ? Theme.shadowOffsetY
                        : (dock.atBottom ? -Theme.shadowOffsetY : 0)
                }
            }
        }


        // Sombra dura de Cómic, igual que en la barra: la misma silueta
        // en negro desplazada, sin MultiEffect (encogía el shader a una
        // raya al compartir la textura).
        Shape {
            visible: Theme.comic && !GameMode.active && !dock.islands
            x: glass.x + (dock.atLeft ? 3 : (dock.atRight ? -3 : 0))
            y: glass.y + (dock.atTop ? 3 : (dock.atBottom ? -3 : 0))
            width: glass.width
            height: glass.height
            antialiasing: true
            preferredRendererType: Shape.CurveRenderer
            opacity: 0.5
            // Difuminada: el piquito de la curva Caparazón se funde con
            // la barra en vez de quedar al aire como una punta suelta.
            layer.enabled: true
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 0.55
                blurMax: 18
            }

            DockPath {
                len: dock.vertical ? glass.height : glass.width
                thick: dock.vertical ? glass.width : glass.height
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: "black"
            }
        }

        Shape {
            id: glass
            // En Liquid Glass la propia capa pinta el cristal, sin sombra
            // exterior que asome alrededor.
            layer.enabled: (Theme.liquidGlass || Theme.comic)
                && !GameMode.active
            layer.effect: Theme.pixel ? pixelEffect
                : (Theme.acuarela ? acuarelaEffect
                    : (Theme.crt ? crtEffect
                        : (Theme.nevada ? nevadaEffect
                    : (Theme.nebula ? nebulaEffect
                    : (Theme.tela ? telaEffect
                        : (Theme.comic ? comicEffect : liquidEffect))))))

            property Component comicEffect: Component {
                ComicSurface {
                    uW: glass.width
                    uH: glass.height
                    // Acento oscurecido: la pieza entera se lee cómic y
                    // el texto claro conserva contraste encima.
                    fill: Qt.darker(Theme.m3Primary, 1.9)
                    outline: 3
                }
            }

            property Component pixelEffect: Component {
                PixelSurface {
                    uW: glass.width
                    uH: glass.height
                    // Acento oscurecido, igual que en Cómic: la pieza
                    // entera se lee pixel y el texto claro conserva
                    // contraste encima.
                    fill: Qt.darker(Theme.m3Primary, 1.9)
                    outline: 3
                }
            }

            property Component acuarelaEffect: Component {
                AcuarelaSurface {
                    uW: glass.width
                    uH: glass.height
                    // Acento oscurecido, igual que en Cómic y Pixel:
                    // el lavado se lee acuarela y el texto claro
                    // conserva contraste encima.
                    fill: Qt.darker(Theme.m3Primary, 2.0)
                    outline: 3
                }
            }

            property Component crtEffect: Component {
                CrtSurface {
                    uW: glass.width
                    uH: glass.height
                    // Fondo negro de terminal; el fósforo del
                    // borde y el glow siguen el énfasis OLED.
                    fill: "#000000"
                    outline: 2.5
                }
            }

            property Component telaEffect: Component {
                TelaSurface {
                    uW: glass.width
                    uH: glass.height
                    // Acento oscurecido, igual que en Cómic y Pixel:
                    // la tela se lee cosida y el texto claro conserva
                    // contraste encima.
                    fill: Qt.darker(Theme.m3Primary, 2.0)
                    outline: 3
                }
            }

            property Component nebulaEffect: Component {
                NebulaSurface {
                    uW: glass.width
                    uH: glass.height
                    // Acento oscurecido, igual que en Cómic y Pixel:
                    // el gas se lee profundo y el texto claro conserva
                    // contraste encima.
                    fill: Qt.darker(Theme.m3Primary, 2.0)
                    outline: 1.6
                }
            }

            property Component nevadaEffect: Component {
                NevadaSurface {
                    uW: glass.width
                    uH: glass.height
                    // Acento oscurecido, igual que en Cómic y Pixel:
                    // la nieve se lee sobre el velo y el texto claro conserva
                    // contraste encima.
                    fill: Qt.darker(Theme.m3Primary, 2.0)
                    outline: 1.8
                }
            }

            property Component liquidEffect: Component {
                LiquidGlass {
                    uW: glass.width
                    uH: glass.height
                }
            }
            // El cristal ocupa el mismo rectángulo que el contenido; el
            // trazado se lleva al borde elegido mapeando sus puntos.
            x: contentClip.x
            y: contentClip.y
            width: contentClip.width
            height: contentClip.height
            opacity: dock.islands ? 0 : 1
            antialiasing: true
            preferredRendererType: Shape.CurveRenderer

            DockPath {
                len: dock.vertical ? glass.height : glass.width
                thick: dock.vertical ? glass.width : glass.height
                strokeWidth: ShellLayout.shellAccentBorder
                    ? Theme.shellOutlineWidth : 0
                strokeColor: ShellLayout.shellAccentBorder
                    ? Theme.shellOutlineColor : "transparent"
                fillColor: Theme.surface
            }

        }

        // Islas del dock: islita de música e isla de apps con la
        // superficie del estilo activo. Solo en esta disposición.
        Loader {
            anchors.fill: parent
            active: dock.islands
            sourceComponent: Component {
                Item {
                    anchors.fill: parent
                    readonly property int pad: 8
                    GlassCard {
                        radius: Theme.capsuleRadius
                        comicStrong: true
                        visible: dock.musicShown
                        fill: Theme.comic
                            ? Qt.darker(Theme.m3Primary, 1.9)
                            : Theme.surface
                        x: dock.vertical
                            ? contentClip.x
                            : contentClip.x + dockRow.x
                                + musicWidget.x - parent.pad
                        y: dock.vertical
                            ? contentClip.y + dockColumn.y
                                + musicTile.y - parent.pad
                            : contentClip.y
                        width: dock.vertical
                            ? Theme.dockHeight
                            : musicWidget.width + parent.pad * 2
                        height: dock.vertical
                            ? musicTile.height + parent.pad * 2
                            : Theme.dockHeight
                    }
                    GlassCard {
                        radius: Theme.capsuleRadius
                        comicStrong: true
                        visible: dock.modApps && dock.dockApps.length > 0
                        fill: Theme.comic
                            ? Qt.darker(Theme.m3Primary, 1.9)
                            : Theme.surface
                        x: dock.vertical
                            ? contentClip.x
                            : contentClip.x + dockRow.x
                                + (dock.musicShown
                                    ? musicWidget.x + musicWidget.width
                                        + dockRow.spacing + 14 : 0)
                                - parent.pad
                        y: dock.vertical
                            ? contentClip.y + dockColumn.y
                                + (dock.musicShown
                                    ? musicTile.y + musicTile.height
                                        + dockColumn.spacing + 14 : 0)
                                - parent.pad
                            : contentClip.y
                        width: dock.vertical
                            ? Theme.dockHeight
                            : dockRow.width - (dock.musicShown
                                    ? musicWidget.width + dockRow.spacing + 14
                                    : 0)
                                - (dock.extraCount > 0
                                    ? dock.extraLength + 26 : 0)
                                + parent.pad * 2
                        height: dock.vertical
                            ? dockColumn.height - (dock.musicShown
                                    ? musicTile.height + dockColumn.spacing + 14
                                    : 0)
                                - (dock.extraCount > 0
                                    ? dock.extraLength + 26 : 0)
                                + parent.pad * 2
                            : Theme.dockHeight
                    }
                    // Isla propia de descargas y papelera,
                    // separada de la de aplicaciones. Sin extras, no
                    // queda capsulita ni hueco.
                    GlassCard {
                        radius: Theme.capsuleRadius
                        comicStrong: true
                        visible: dock.extraCount > 0
                        fill: Theme.comic
                            ? Qt.darker(Theme.m3Primary, 1.9)
                            : Theme.surface
                        x: dock.vertical
                            ? contentClip.x
                            : contentClip.x + dockRow.x + dockRow.width
                                - dock.extraLength - parent.pad
                        y: dock.vertical
                            ? contentClip.y + dockColumn.y
                                + dockColumn.height - dock.extraLength
                                - parent.pad
                            : contentClip.y
                        width: dock.vertical
                            ? Theme.dockHeight
                            : dock.extraLength + parent.pad * 2
                        height: dock.vertical
                            ? dock.extraLength + parent.pad * 2
                            : Theme.dockHeight
                    }
                }
            }
        }

        Item {
            id: contentClip
            // El cuerpo se pega al filo; el recorte del revelado entra desde
            // el lado de dentro.
            x: dock.vertical ? (dock.atLeft ? 0 : parent.width - width) : 0
            y: dock.vertical ? 0 : (dock.atTop ? 0 : parent.height - height)
            width: dock.vertical ? Theme.dockHeight : parent.width
            height: dock.vertical ? parent.height : Theme.dockHeight
            clip: true

            Row {
                id: dockRow
                visible: !dock.vertical
                // Ancho real del contenido: si la fila usara su implícito,
                // las apps saltarían al tamaño final mientras la tarjeta
                // de música todavía crece.
                width: dock.contentLength
                anchors.verticalCenter: parent.verticalCenter
                // Centrada en el cristal: el recorte mide dockWidth + el aire
                // de la sombra, y centrar sobre dockWidth dejaba el margen
                // izquierdo pegado y el derecho enorme.
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6

                // Qt 6 quitó la propiedad `alignment` de las filas: los hijos
                // se quedan arriba, pegados al borde del cristal. La fila ya
                // no los mueve en vertical, así que se centran aquí.
                MusicWidget {
                    id: musicWidget
                    visible: dock.modMusic && hasPlayer
                    orientationActive: !dock.vertical
                    y: Math.round((dockRow.height - height) / 2)
                    onActivated: dock.openMusicMenu()
                }

                // Hueco extra solo entre la islita de música y la de apps:
                // la separación entre iconos queda como en Cápsula para
                // que el dock no crezca en Islas.
                Item {
                    visible: dock.islands && dock.musicShown
                    width: 14
                    height: 1
                }

                Repeater {
                    model: dock.modApps ? dock.dockApps : []

                    delegate: DockApp {
                        y: Math.round((dockRow.height - height) / 2)
                        app: modelData
                        instanceCount: dock.countFor(modelData)
                        focused: dock.isFocused(modelData)
                        placement: dock.position
                        onActivated: function(newInstance) {
                            appMenu.close();
                            dock.launch(modelData, newInstance);
                        }
                        onMenuRequested: function(anchor) {
                            dock.openAppMenu(modelData, anchor);
                        }
                    }
                }

                // Hueco extra solo entre la isla de apps y la de extras.
                Item {
                    visible: dock.islands && dock.extraCount > 0
                        && dock.modApps && dock.dockApps.length > 0
                    width: 14
                    height: 1
                }

                Repeater {
                    model: dock.extraModules
                    delegate: ExtraModuleButton {
                        required property string modelData
                        kind: modelData
                        placement: dock.position
                        y: Math.round((dockRow.height - height) / 2)
                    }
                }
            }

            Column {
                id: dockColumn
                visible: dock.vertical
                anchors.horizontalCenter: parent.horizontalCenter
                // Centrada en el cristal con el largo plegado (y su aire de
                // sombra): al desplegar, la carátula se queda donde está y la
                // tarjeta sólo crece hacia abajo.
                y: dock.vertical
                    ? Math.round((dock.collapsedLength + 2 * dock.lengthPad
                        - dock.restContent) / 2)
                    : 0
                spacing: 6

                // En columna: carátula y mini visualizador de barritas;
                // los controles salen en popup al pasar el puntero.
                MusicWidget {
                    id: musicTile
                    visible: dock.modMusic && hasPlayer
                    compact: true
                    orientationActive: dock.vertical
                    x: Math.round((dockColumn.width - width) / 2)
                    onActivated: dock.openMusicMenu()
                }

                Item {
                    visible: dock.islands && dock.musicShown
                    width: 1
                    height: 14
                }

                Repeater {
                    model: dock.modApps ? dock.dockApps : []

                    delegate: DockApp {
                        x: Math.round((dockColumn.width - width) / 2)
                        app: modelData
                        instanceCount: dock.countFor(modelData)
                        focused: dock.isFocused(modelData)
                        placement: dock.position
                        onActivated: function(newInstance) {
                            appMenu.close();
                            dock.launch(modelData, newInstance);
                        }
                        onMenuRequested: function(anchor) {
                            dock.openAppMenu(modelData, anchor);
                        }
                    }
                }

                Item {
                    visible: dock.islands && dock.extraCount > 0
                        && dock.modApps && dock.dockApps.length > 0
                    width: 1
                    height: 14
                }

                Repeater {
                    model: dock.extraModules
                    delegate: ExtraModuleButton {
                        required property string modelData
                        kind: modelData
                        placement: dock.position
                        x: Math.round((dockColumn.width - width) / 2)
                    }
                }
            }
        }
    }

    function animateDockWidth(next) {
        const current = dock.dockWidth;
        widthBounce.stop();
        if (next === current)
            return;
        const grow = next > current;
        const distance = Math.abs(next - current);
        const overshoot = Math.min(16, Math.max(5, Math.round(distance * 0.30)));

        if (grow) {
            widthBounceOut.from = current;
            widthBounceOut.to = next + overshoot;
            widthBounceOut.duration = 130;
            widthBounceBack.from = next + overshoot;
            widthBounceBack.to = next;
            widthBounceBack.duration = 190;
        } else {
            widthBounceOut.from = current;
            widthBounceOut.to = next;
            widthBounceOut.duration = 180;
            widthBounceBack.from = next;
            widthBounceBack.to = next;
            widthBounceBack.duration = 1;
        }

        widthBounce.restart();
    }

    function normalizeId(id) {
        return String(id || "").toLowerCase().replace(/\.desktop$/, "");
    }

    function entryMatchesAppId(entry, id) {
        return DockEntries.matchesAppId(entry, id);
    }

    // El appId de una ventana no siempre coincide con el id del .desktop ni
    // con el nombre del icono. Se busca por id, por heurística y finalmente
    // por StartupWMClass/nombre antes de caer al icono genérico.
    function desktopEntryForAppId(value) {
        const raw = String(value || "");
        if (!raw)
            return null;

        const id = normalizeId(raw);
        if (dock.appEntryCache[id] !== undefined)
            return dock.appEntryCache[id];

        const candidates = [raw, id];
        for (let i = 0; i < candidates.length; ++i) {
            const entry = DesktopEntries.byId(candidates[i]);
            if (entry) {
                dock.appEntryCache[id] = entry;
                return entry;
            }
        }

        const guessed = DesktopEntries.heuristicLookup(raw)
            || DesktopEntries.heuristicLookup(id)
            || DesktopEntries.heuristicLookup(displayName(raw));
        if (guessed) {
            dock.appEntryCache[id] = guessed;
            return guessed;
        }

        const entries = DesktopEntries.applications
            ? DesktopEntries.applications.values
            : [];
        for (let i = 0; i < entries.length; ++i) {
            const entry = entries[i];
            if (entry && DockEntries.matchesAppId(entry, raw)) {
                if (entries.length > 0)
                    dock.appEntryCache[id] = entry;
                return entry;
            }
        }

        if (entries.length > 0)
            dock.appEntryCache[id] = null;
        return null;
    }

    function matchesApp(app, appId) {
        const key = normalizeId(appId);
        if (!key)
            return false;

        const candidates = app.matches || [app.entryId];
        for (let i = 0; i < candidates.length; ++i) {
            if (key === normalizeId(candidates[i]))
                return true;
        }
        return false;
    }

    function appId(app) {
        if (!app)
            return "";
        if (app.focusId)
            return normalizeId(app.focusId);
        if (app.matches && app.matches.length > 0)
            return normalizeId(app.matches[0]);
        return normalizeId(app.entryId || app.key);
    }

    function isPinned(app) {
        const id = appId(app);
        if (!id)
            return false;
        for (let i = 0; i < dock.pinnedApps.length; ++i) {
            if (matchesApp(dock.pinnedApps[i], id))
                return true;
        }
        return false;
    }

    function desktopEntry(app) {
        if (!app)
            return null;
        const value = app.focusId
            || (app.matches && app.matches[0])
            || app.entryId
            || app.key;
        return desktopEntryForAppId(value)
            || DesktopEntries.heuristicLookup(app.name);
    }

    function cleanCommand(command) {
        const result = [];
        for (let i = 0; i < (command || []).length; ++i) {
            const arg = String(command[i]);
            if (arg.indexOf("@@") !== 0)
                result.push(arg);
        }
        return result;
    }

    function matchesFor(app, id) {
        const result = [];
        const candidates = [id, app.focusId, app.entryId]
            .concat(app.matches || []);
        for (let i = 0; i < candidates.length; ++i) {
            const candidate = normalizeId(candidates[i]);
            if (candidate && result.indexOf(candidate) === -1)
                result.push(candidate);
        }
        return result;
    }

    function savePinned(list) {
        pinsAdapter.pinned = list;
        pinsFile.writeAdapter();
    }

    function pinApp(app) {
        if (!app || isPinned(app))
            return;

        const entry = desktopEntry(app);
        const id = entry ? entry.id : appId(app);
        const command = entry && entry.command && entry.command.length > 0
            ? cleanCommand(entry.command)
            : (app.command || []);
        const newCommand = app.newCommand && app.newCommand.length > 0
            ? app.newCommand
            : command;

        const pinnedApp = {
            key: "pinned:" + id,
            name: entry && entry.name ? entry.name : app.name,
            entryId: entry ? entry.id + ".desktop" : (app.entryId || id + ".desktop"),
            icon: entry && entry.icon ? entry.icon : app.icon,
            matches: matchesFor(app, id),
            command: command,
            newCommand: newCommand,
            pinned: true
        };

        savePinned(dock.pinnedApps.concat([pinnedApp]));
    }

    function unpinApp(app) {
        const id = appId(app);
        if (!id)
            return;
        const next = [];
        for (let i = 0; i < dock.pinnedApps.length; ++i) {
            if (!matchesApp(dock.pinnedApps[i], id))
                next.push(dock.pinnedApps[i]);
        }
        if (next.length !== dock.pinnedApps.length)
            savePinned(next);
    }

    function openAppMenu(app, anchorItem) {
        if (!app || !anchorItem)
            return;

        // Segundo clic derecho sobre el mismo icono = cerrar. Si el menú
        // estaba abierto en otra app, se cierra y se abre en la nueva.
        const id = appId(app);
        const openId = appMenu.app ? appId(appMenu.app) : "";
        if (appMenu.opened && id && id === openId) {
            appMenu.close();
            return;
        }

        if (appMenu.opened)
            appMenu.close();
        appMenu.app = app;
        appMenu.entry = desktopEntry(app);
        appMenu.pinned = isPinned(app);
        appMenu.anchorItem = anchorItem;
        Qt.callLater(function() { appMenu.open(); });
    }

    function countFor(app) {
        let count = 0;
        const ids = dock.windowAppIds || [];
        for (let i = 0; i < ids.length; ++i) {
            if (matchesApp(app, ids[i]))
                ++count;
        }
        return count;
    }

    function isFocused(app) {
        return matchesApp(app, dock.activeAppId);
    }

    function displayName(appId) {
        let name = normalizeId(appId);
        if (name.indexOf("org.kde.") === 0)
            name = name.substring(8);
        name = name.replace(/[._-]+/g, " ").trim();
        return name ? name.charAt(0).toUpperCase() + name.slice(1) : appId;
    }

    // Los nombres con los que se puede llamar a una app: id del .desktop,
    // appId de la ventana y clase de arranque. Se pasan todos porque el
    // nombre de la ventana no siempre coincide con el del icono.
    function targetIdsFor(app) {
        const ids = [];
        const candidates = [app.focusId, app.entryId].concat(app.matches || []);
        for (let i = 0; i < candidates.length; ++i) {
            const id = normalizeId(candidates[i]);
            if (id && ids.indexOf(id) === -1)
                ids.push(id);
        }
        return ids;
    }

    // KWin decide qué hacer con la ventana: si está minimizada la restaura, si
    // la app está enfocada la minimiza y si no la enfoca.
    function activateApp(app) {
        const ids = targetIdsFor(app);
        if (ids.length === 0)
            return;

        windowActionProcess.target = ids.join("|");
        windowActionProcess.active = dock.activeAppId;

        // Una acción en curso no se puede cambiar: se cancela y se lanza la
        // nueva, que si no se perdería el clic.
        if (windowActionProcess.running) {
            windowActionProcess.running = false;
            Qt.callLater(function() {
                windowActionProcess.running = true;
            });
            return;
        }

        windowActionProcess.running = true;
    }

    function launch(app, newInstance) {
        // Las apps que ya tienen ventanas se enfocan en vez de duplicarse.
        if (app.pinned === false || (!newInstance && countFor(app) > 0)) {
            activateApp(app);
            return;
        }

        const command = newInstance ? app.newCommand : app.command;
        if (command && command.length > 0) {
            // Fuera del cgroup del servicio: si no, systemd mata la app al
            // reiniciar la shell (KillMode=control-group por defecto).
            Quickshell.execDetached(
                ["systemd-run", "--user", "--scope", "--collect"]
                    .concat(command));
            return;
        }

        // Respaldo para apps ancladas sin comando resuelto por DesktopEntries.
        // "gio launch" trata su argumento como una RUTA, no como un id de
        // .desktop, así que con el id pelado busca ./app.desktop en el
        // directorio actual y falla. openapp.sh resuelve el archivo en las
        // rutas de aplicaciones y le pasa la ruta completa.
        if (app.entryId)
            Quickshell.execDetached([dock.openAppScript, app.entryId]);
    }

    BarDockMusicControls {
        id: musicPopup
        anchorItem: musicTile
        placement: dock.atLeft ? "left" : "right"
        player: musicTile.player
        coverSource: musicTile.coverSource
        trackTitle: musicTile.trackTitle
        trackArtist: musicTile.trackArtist
        opened: dock.musicPopupOpen
    }

    // Capa modal a pantalla completa para cerrar el menú al pulsar fuera.
    // El hueco del dock deja pasar los clics a los iconos, igual que la
    // barrera que usa el menú de la bandeja.
    PanelWindow {
        id: menuClickCatcher
        screen: dock.screen
        visible: appMenu.opened
        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }
        exclusiveZone: 0
        focusable: false
        color: "transparent"

        mask: Region {
            x: 0
            y: 0
            width: dock.screen ? dock.screen.width : dock.width
            height: dock.screen ? dock.screen.height : dock.height

            Region {
                x: dock.x + hitArea.x
                y: dock.y + hitArea.y
                width: hitArea.width
                height: hitArea.height
                intersection: Intersection.Subtract
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onPressed: appMenu.close()
        }
    }
}

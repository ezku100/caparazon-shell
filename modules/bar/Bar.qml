import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import QtQuick.Layouts
import "../../theme"
import "../../components"
import "../appmenu"
import "../secondmenu"
import "../music"
import "../dock"
import "BarSmartHide.js" as BarSmartHide
import "BarConfig.js" as BarConfig
import "../../theme/BarDockFusion.js" as BarDockFusion
import "../../theme/TouchGestures.js" as TouchGestures

// Caparazón — barra superior.
// Panel layer-shell anclado arriba, forma "nacida del borde" y acabado
// SÓLIDO tipo Material (sin blur).
PanelWindow {
    id: bar

    required property var modelData
    screen: modelData
    property var powerMenuState: null
    property var appMenuState: null
    property var secondMenuState: null
    property var clipboardHistory: null
    property var notificationHistory: null
    property var trayMenuState: null
    property var notificationServer: null
    property var workspacesService: null
    property var musicSettings: null
    property string activeWindowAppId: ""
    // Ventanas normales con su geometría (las publica ActiveWindowService).
    property var windows: []
    property var windowAppIds: []
    // Apagada desde el panel: se oculta, no se destruye (sus menús siguen
    // disponibles desde el dock y los atajos).
    property bool shown: true
    property int cpuUsage: 0
    property int ramUsage: 0
    property int gpuUsage: 0
    property int swapUsage: 0
    property int networkUsage: 0
    property var resources: null
    // Estado global de la shell (no molestar, mantener despierto).
    property var quickState: null
    // Expuesto como propiedad para que las barreras de la barra puedan
    // parar/reiniciar el temporizador de revelado táctil.
    property var touchHide: touchHideTimer

    readonly property var activeTrayMenu: trayMenuState ? trayMenuState.active : null

    // En pantallas angostas (por ejemplo el monitor vertical de 1080 px) los
    // seis anillos no caben entre el reloj y la bandeja sin tapar el reloj.
    // Se ocultan ahí; la bandeja conserva su sitio y el resto sigue igual.
    readonly property bool compactBar: bar.screen ? bar.screen.width < 1400 : false
    // Aún más estrecha (p. ej. 1280 lógicos): la ventana activa queda sólo con icono.
    readonly property bool narrowBar: bar.screen ? bar.screen.width < 1100 : false
    // Umbrales por ancho REAL de la barra (no del monitor): al reducir el
    // ancho configurable, primero se oculta el título de la ventana activa,
    // después la ventana activa y por último los escritorios, para que ningún
    // grupo se monte sobre otro.
    readonly property bool tightHorizontal: bar.width < 1020
    readonly property bool extremeHorizontal: bar.width < 760
    // En pantallas de poca altura la barra vertical no puede apilar anillos,
    // bandeja e iconos sin chocar con el reloj: los anillos se apartan.
    readonly property bool shortVertical: bar.screen ? bar.screen.height < 1200 : false

    function closeTrayMenu() {
        if (!activeTrayMenu)
            return;
        const top = typeof activeTrayMenu.topMenu === "function"
            ? activeTrayMenu.topMenu()
            : activeTrayMenu;
        top.close();
    }

    // El modo es opcional: sin él se abre en Apps (clic izquierdo). El clic
    // derecho del lanzador pide "wallpapers" para entrar directo en Fondos;
    // si el menú ya estaba abierto en otro modo, cambia a él sin cerrarlo.
    function openAppMenu(mode) {
        closeTrayMenu();
        if (!appMenuState)
            return;
        if (secondMenuState && secondMenuState.opened)
            secondMenuState.close();
        const wanted = mode ? String(mode) : "apps";
        if (appMenuState.opened) {
            if (mode && appMenuState.mode !== wanted) {
                appMenuState.mode = wanted;
                if (wanted === "apps")
                    appMenuState.category = "all";
                return;
            }
            appMenuState.close();
            return;
        }
        appMenuState.open(bar.screen, mode || undefined);
    }

    // La categoría es opcional: el reloj pide "calendario" y los anillos del
    // monitor "sistema".
    function openSecondMenu(category) {
        closeTrayMenu();
        if (!secondMenuState)
            return;
        if (secondMenuState.opened) {
            secondMenuState.close();
            return;
        }
        secondMenuState.open(bar.screen, category || "calendario");
    }

    function openPowerMenu() {
        closeTrayMenu();
        if (appMenuState && appMenuState.opened)
            appMenuState.close();
        if (powerMenuState)
            powerMenuState.open(bar.screen);
    }

    function openMusicMenu() {
        closeTrayMenu();
        if (!secondMenuState)
            return;
        if (secondMenuState.opened && secondMenuState.category === "musica") {
            secondMenuState.close();
            return;
        }
        if (secondMenuState.opened)
            secondMenuState.close();
        secondMenuState.open(bar.screen, "musica");
    }

    function touchAction(action) {
        if (action === "apps") {
            bar.openAppMenu();
        } else if (action === "quick") {
            bar.openSecondMenu("rapidas");
        } else if (action === "workspace-next" || action === "workspace-prev") {
            if (bar.workspacesService
                    && typeof bar.workspacesService.stepWorkspace === "function") {
                bar.workspacesService.stepWorkspace(
                    bar.screen ? bar.screen.name : "",
                    TouchGestures.workspaceStep(
                        action === "workspace-next" ? "left" : "right"));
            }
        }
    }

    function performSwipe(direction) {
        const action = TouchGestures.actionForSwipe(direction);
        if (!action)
            return false;
        bar.touchAction(action);
        return true;
    }

    function leftComponent(id) {
        if (id === "launcher")
            return launcherComponent;
        if (id === "workspaces")
            return workspacesComponent;
        if (id === "activeWindow")
            return activeWindowComponent;
        return null;
    }

    function statusComponent(id) {
        switch (String(id || "")) {
        case "network":
            return statusNetworkComponent;
        case "battery":
            return statusBatteryComponent;
        case "powerProfile":
            return statusPowerProfileComponent;
        case "bluetooth":
            return statusBluetoothComponent;
        case "mic":
            return statusMicComponent;
        case "volume":
            return statusVolumeComponent;
        case "quickSettings":
            return statusQuickSettingsComponent;
        case "power":
            return statusPowerComponent;
        }
        return null;
    }

    // El labio clásico conserva el ancho fraccional de siempre
    // (ShellLayout.effectiveBarWidth). Las formas Contenida y Píldora ocupan
    // el ancho completo con sólo su inset de forma, sin espacios sobrantes.
    readonly property bool lipShape: Theme.barShape === "lip"
    // La barra unificada ocupa todo el ancho para que quepan todos los
    // iconos del dock y el reproductor en una sola línea.
    readonly property int sideMargin: bar.fusedWithDock ? 0
        : Math.round(((screen ? screen.width : 1920) * (1 - ShellLayout.effectiveBarWidth)) / 2)
    readonly property real touchBarWidthFrac:
        bar.fusedWithDock ? 1 : ShellLayout.effectiveBarWidth
    // Modo Marea: barra a todo el ancho y fondo transparente para que se vea
    // el visualizador que va detrás.
    readonly property bool marea: ShellLayout.mareaActive

    // ── Apariencia del perfil visual ─────────────────────────────────────
    // El labio clásico (GlassPath) sólo se usa con forma "lip" y superficie
    // sólida (caparazon, ambxst-default). Los demás perfiles —contenidos,
    // píldora o superficies con degradado/halftone— pintan su superficie con
    // StyledSurface y comparten la misma sombra de elevación.
    readonly property var barSurfaceStyle: Theme.surfaces && Theme.surfaces.bar
        ? Theme.surfaces.bar : null
    readonly property string barSurfaceKind: bar.barSurfaceStyle
        && bar.barSurfaceStyle.kind ? String(bar.barSurfaceStyle.kind) : "solid"
    readonly property bool classicBar:
        Theme.barShape === "lip" && bar.barSurfaceKind === "solid"
    // Labio con degradado/halftone: StyledSurface dibuja la silueta cóncava
    // para que la forma elegida se aplique también a esos perfiles.
    readonly property bool lipSurface:
        Theme.barShape === "lip" && !bar.classicBar
    readonly property int barRadius: Theme.barShape === "pill"
        ? (Theme.roundness === 0 ? 0 : Math.round(Theme.barHeight / 2))
        : (Theme.barShape === "contained"
            ? (Theme.roundness === 0 ? 0 : Math.min(Theme.radius, 12))
            : Theme.radius)
    // Forma del shell (geometría Ambxst/Caparazón): las tres formas comparten
    // exactamente el mismo ancho y tamaño (barWidthFrac, centrado); sólo
    // cambian la silueta y el inset respecto al filo. Los botones finales
    // quedan a 8 px del borde visible en Contenida/Píldora (sin huecos).
    readonly property bool thinContainedFrame:
        Theme.barShape === "contained"
        && Theme.barStyle.frame === true
        && bar.barFrameBorderWidth > 0
    readonly property int containedEdgeInset:
        bar.thinContainedFrame ? Math.min(bar.barFrameBorderWidth, 4) : 4
    readonly property int shapeEdgeInset: bar.marea ? 0
        : (Theme.barShape === "lip" ? 0
            : (Theme.barShape === "pill" ? 4 : bar.containedEdgeInset))
    // Sin inset lateral extra: Labio, Contenida y Píldora conservan el mismo
    // ancho al cambiar de forma (no se extienden a los lados).
    readonly property int shapeSideInset: 0
    readonly property color barBaseColor: {
        const surface = bar.barSurfaceStyle;
        const stops = surface && surface.stops ? surface.stops : null;
        if (stops && stops.length > 0 && stops[0].color)
            return stops[0].color;
        return Theme.surface;
    }
    readonly property int barSurfaceBorderWidth: {
        const border = bar.barSurfaceStyle && bar.barSurfaceStyle.border
            ? bar.barSurfaceStyle.border : null;
        const width = border ? Number(border.width) : 0;
        return isFinite(width) && width > 0 ? width : 0;
    }
    readonly property bool barBorderVisible:
        Theme.barStyle.showBorder === true
        || Theme.barStyle.frame === true
        || bar.barSurfaceBorderWidth > 0
    readonly property color barBorderColor: {
        const border = bar.barSurfaceStyle && bar.barSurfaceStyle.border
            ? bar.barSurfaceStyle.border : null;
        return border && border.color ? border.color : Theme.m3Outline;
    }
    // El marco (frame) de Caelestiax/GNOME añade un borde propio cuando la
    // superficie no trae uno; se limita para no invadir los módulos.
    readonly property int barFrameBorderWidth: {
        const value = Number(Theme.barStyle.frameThickness);
        if (!isFinite(value) || value <= 0)
            return 0;
        return Math.min(Math.round(value), 4);
    }
    readonly property bool barFrameOverlay:
        !bar.classicBar
        && !bar.lipSurface
        && Theme.barStyle.frame === true
        && bar.barSurfaceBorderWidth === 0
        && bar.barFrameBorderWidth > 0

    // Aire de los extremos en la barra horizontal: el labio del trazo deja
    // la pared visible radiusTop px dentro del frame y el aire de la sombra
    // suma shadowPad; sin descontarlos el lanzador y el botón de apagado
    // quedaban a 2 px del filo.
    // Margen de los extremos del carril: el labio conserva el aire clásico
    // del trazo; Contenida y Píldora pegan los botones finales al borde de la
    // isla/barra (8 px interiores) en vez de dejar huecos sobrantes.
    readonly property int compactEdgePadding: 8
    readonly property int verticalEndMargin: bar.lipShape
        ? Theme.padH + Theme.radiusTop : bar.compactEdgePadding
    readonly property int edgeMargin: bar.lipShape
        ? bar.sideMargin + Theme.radiusTop + Theme.padH
        : bar.sideMargin + bar.compactEdgePadding

    // Borde al que se pega: "top" (por defecto), "bottom", "left" o "right".
    // Todo lo que mira al borde (forma, sombra, entrada) se espeja. En los
    // laterales la barra es vertical: mismo grosor y todo el alto.
    property string position: "top"
    // Anclada: siempre visible y reservando su franja (comportamiento de
    // siempre). Dinámica: oculta hasta que el ratón toca el filo del borde
    // y se aparta al dejarla, igual que el dock. Se elige en Configs.
    property bool anchored: true
    property bool pointerOnBar: false
    // Con el puntero fuera no se retira de golpe: se marca y la gracia decide.
    property bool pointerLeft: false
    // Con un menú abierto la barra no se aparta aunque el ratón salga.
    readonly property bool menuOpen: (secondMenuState && secondMenuState.opened)
        || (powerMenuState && powerMenuState.opened)
        || (appMenuState && appMenuState.opened)
        || bar.activeTrayMenu !== null

    // El modo edición de la barra (marcos redondeados para arrastrar los
    // módulos) vive solo mientras el panel Barra y dock está abierto. Al
    // cerrarlo o cambiar de categoría se apaga al instante, sin esperar a
    // que termine la animación de cierre ni a que se destruya el panel.
    Connections {
        target: bar.secondMenuState

        function onOpenedChanged() {
            if (!bar.secondMenuState || !bar.secondMenuState.opened)
                BarLayout.endEdit();
        }

        function onCategoryChanged() {
            if (!bar.secondMenuState || !bar.secondMenuState.opened
                    || bar.secondMenuState.category !== "barra-dock")
                BarLayout.endEdit();
        }
    }

    // El botón «Listo» termina el modo edición al momento: primero cancela el
    // arrastre que estuviera en curso y después apaga los marcos de la barra.
    function finishBarEdit() {
        if (horizontalContent.item
                && typeof horizontalContent.item.cancelModuleDrag === "function")
            horizontalContent.item.cancelModuleDrag();
        BarLayout.endEdit();
    }
    readonly property string pointerSmartState:
        BarSmartHide.stateFor(bar.anchored, bar.pointerOnBar)
    readonly property var proximityMetrics: ({
        position: bar.position,
        screenName: bar.screen ? bar.screen.name : "",
        screenWidth: bar.screen ? bar.screen.width : 0,
        screenHeight: bar.screen ? bar.screen.height : 0,
        barThickness: Theme.barHeight,
        barWidthFrac: bar.touchBarWidthFrac
    })
    readonly property bool windowNear:
        BarSmartHide.anyWindowNear(bar.proximityMetrics, bar.windows, Theme.smartHideMargin)
            || (bar.windows.length === 0 && bar.windowAppIds.length > 0)
    // Con una notificación activa la barra se muestra aunque el auto-ocultado
    // la hubiera retirado: el chip de aviso vive en ella y así se ve al
    // instante (y se puede tocar para descartarlo). No molestar la respeta.
    readonly property bool notificationVisible:
        bar.notificationServer !== null
        && bar.notificationServer.trackedNotifications !== null
        && bar.notificationServer.trackedNotifications.values.length > 0
        && !(bar.quickState && bar.quickState.doNotDisturb)
    readonly property string smartState: bar.notificationVisible
        ? "revealed"
        : BarSmartHide.smartStateFor(bar.anchored, bar.pointerOnBar, bar.windowNear)
    readonly property bool wantsReveal:
        bar.shown && (bar.anchored || bar.smartState === "revealed")
            && !ShellLayout.mareaSwitching

    // Barra unificada: el dock se muestra dentro de la misma línea que la
    // barra cuando ambos comparten borde; nunca se apila ni se superpone.
    readonly property bool fusedWithDock:
        BarDockFusion.sameEdge(ShellLayout.effectiveBarPosition,
            ShellLayout.effectiveDockPosition, Theme.dockVariant, bar.marea)
        && ShellLayout.barAndDockFused(bar.screen)

    readonly property bool atBottom: bar.position === "bottom"
    readonly property bool atLeft: bar.position === "left"
    readonly property bool atRight: bar.position === "right"
    readonly property bool vertical: bar.atLeft || bar.atRight
    // Cada orientación vive en su propio Loader: solo se instancia el grupo
    // que se ve. La bandeja activa se expone a través del item cargado.
    readonly property var activeTray: bar.vertical
        ? (verticalContent.item ? verticalContent.item.trayV : trayFallback)
        : (horizontalContent.item && horizontalContent.item.tray
            ? horizontalContent.item.tray : trayFallback)

    anchors {
        top: bar.vertical ? true : !bar.atBottom
        bottom: bar.vertical ? true : bar.atBottom
        left: bar.vertical ? bar.atLeft : true
        right: bar.vertical ? bar.atRight : true
    }
    // La ventana ocupa siempre todo el monitor; el labio conserva su ancho
    // fraccional (sideMargin) y Contenida/Píldora usan su inset de forma.
    margins {
        top: 0
        bottom: 0
        // La ventana cubre siempre el monitor (o el grosor en vertical). Así
        // cambiar Forma en caliente no depende de redimensionar la superficie
        // layer-shell; el ancho del labio se aplica dentro del frame.
        left: 0
        right: 0
    }

    // Acabado SÓLIDO tipo Material 3 (sin blur ni borde): superficie opaca.
    // El alto incluye el aire inferior de la sombra; exclusiveZone reserva
    // sólo la franja de la barra para el resto de ventanas.
    // No se mapea hasta que display.json está cargado: si naciera con el
    // valor por defecto (anclada) reservaría su franja en KWin y al pasar a
    // dinámica las ventanas se quedarían con un hueco arriba.
    visible: bar.shown && ShellLayout.loaded
    // Horizontal: 40 px de alto más el aire de la sombra. Vertical: 40 px de
    // ancho (mismo grosor) y todo el alto del monitor.
    implicitWidth: bar.vertical
        ? Theme.barHeight + Theme.shadowPad
        : (screen ? screen.width : 0)
    // En Modo Marea la ventana crece hasta el alto máximo del visualizador
    // (1.5 veces la barra) para que la onda quepa; la franja reservada a las
    // ventanas sigue siendo sólo la barra (exclusiveZone).
    implicitHeight: bar.vertical
        ? (screen ? screen.height : 0)
        : (bar.marea ? Math.round(Theme.barHeight * 1.5)
            : Theme.barHeight + Theme.shadowPad)
    // Dinámica y oculta no reserva franja: las ventanas llegan al borde.
    exclusiveZone: bar.shown
        ? BarSmartHide.exclusiveZone(bar.anchored, Theme.barHeight,
            bar.shapeEdgeInset)
        : 0
    color: "transparent"
    // KWin clasifica las superficies layer-shell por su scope
    // (`scopeToType` en layershellv1window.cpp). Sin un scope conocido
    // ("quickshell" por defecto) la barra sería una ventana Normal: el
    // efecto Overview la mete en su WindowHeap y, al no tener celda de
    // layout (skipSwitcher), su miniatura colapsa hacia la esquina
    // superior izquierda. "dock" la trata como panel nativo: se reserva
    // igual y en Overview se oculta limpiamente con el resto de paneles.
    // En niri el namespace es sólo metadato; no cambia la capa ni el ancla.
    WlrLayershell.namespace: "dock"

    // La zona de sombra no debe tragarse clics: sólo la barra es clicable.
    // Oculta, la ventana sólo acepta el puntero en una franja del filo: así
    // se puede volver a llamar sin que la barra tape nada.
    mask: Region { item: hitArea }
    Item {
        id: hitArea
        // La ventana mide el largo del borde y, en el eje corto, el grosor
        // de la barra más el aire de la sombra.
        readonly property var rect: BarSmartHide.maskRect(bar.smartState, {
            position: bar.position,
            surfaceWidth: bar.vertical
                ? Theme.barHeight + Theme.shadowPad
                : (bar.screen ? bar.screen.width : bar.width),
            surfaceHeight: bar.vertical
                ? (bar.screen ? bar.screen.height : bar.height)
                : Theme.barHeight + Theme.shadowPad,
            barThickness: Theme.barHeight,
            shadowPad: Theme.shadowPad,
            hotEdge: Theme.barHotEdge,
            edgeInset: bar.shapeEdgeInset,
            barWidthFrac: bar.vertical ? 1 : bar.touchBarWidthFrac
        })
        x: rect.x
        y: rect.y
        width: rect.width
        height: rect.height

        // Toque en el filo (o en el fondo de la barra): la revela y la
        // mantiene unos segundos aunque el dedo no genere hover. En tactil
        // no hay cursor que acerque al borde, así que sin esto la barra
        // dinámica era imposible de abrir.
        MouseArea {
            id: revealArea
            property real pressX: 0
            property real pressY: 0
            property bool wasRevealed: false
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onPressed: function(mouse) {
                revealArea.pressX = mouse.x;
                revealArea.pressY = mouse.y;
                revealArea.wasRevealed = bar.anchored
                    || bar.smartState !== "hidden";
                bar.touchHide.stop();
                bar.pointerLeft = false;
                bar.pointerOnBar = true;
            }
            onReleased: function(mouse) {
                const dir = TouchGestures.direction(revealArea.pressX,
                    revealArea.pressY, mouse.x, mouse.y,
                    Theme.touchSwipeThreshold);
                if (dir) {
                    if (revealArea.wasRevealed)
                        bar.performSwipe(dir);
                    else if (!bar.menuOpen && !barHover.hovered)
                        bar.touchHide.restart();
                    return;
                }
                if (!bar.menuOpen && !barHover.hovered)
                    bar.touchHide.restart();
            }
            onCanceled: {
                if (!bar.menuOpen && !barHover.hovered)
                    bar.touchHide.restart();
            }
            onClicked: {}
        }
    }

    // El puntero al filo devuelve la barra y la mantiene mientras esté
    // encima o haya un menú abierto, como el dock.
    HoverHandler {
        id: barHover
        onHoveredChanged: {
            if (hovered) {
                touchHide.stop();
                hideGrace.stop();
                bar.pointerLeft = false;
                bar.pointerOnBar = true;
            } else {
                bar.pointerLeft = true;
                if (!bar.menuOpen)
                    hideGrace.restart();
            }
        }
    }

    // Margen antes de volver a apartarla: si el ratón va hacia ella, no
    // debe esconderse por el camino.
    Timer {
        id: hideGrace
        interval: Theme.barHideGrace
        onTriggered: if (!bar.menuOpen && bar.pointerLeft)
            bar.pointerOnBar = false
    }

    // Tras un toque, la barra sigue disponible para pulsar sus botones y se
    // retira cuando pasa el tiempo (salvo que haya hover o un menú abierto).
    Timer {
        id: touchHideTimer
        interval: Theme.touchRevealHold
        onTriggered: {
            if (!bar.menuOpen && !barHover.hovered)
                bar.pointerOnBar = false;
        }
    }

    Connections {
        target: bar
        function onMenuOpenChanged() {
            if (bar.menuOpen) {
                touchHide.stop();
            } else if (bar.pointerOnBar && !barHover.hovered) {
                touchHide.restart();
            }
        }
    }

    onMenuOpenChanged: if (!menuOpen && pointerLeft)
        hideGrace.restart()

    // Mismo efecto que el dock: el show/hide es un deslizamiento fuera de
    // pantalla con fundido corto (Behavior en frame.x/y/opacity). `reveal`
    // sólo se usa para el repliegue al cambiar de borde en Modo Marea.
    property real reveal: 1
    Connections {
        target: ShellLayout
        function onMareaSwitchingChanged() {
            bar.reveal = ShellLayout.mareaSwitching ? 0 : 1;
        }
    }
    Behavior on reveal {
        NumberAnimation {
            duration: ShellLayout.mareaSwitching ? Theme.dur : 460
            easing.type: Easing.OutCubic
        }
    }

    // Modo Marea: visualizador de onda rellena como fondo de la barra. El
    // Loader sólo existe mientras el modo está activo; al salir se desvanece
    // durante el repliegue de la barra antes de destruirse.
    Loader {
        id: mareaVisualizer
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: Math.round(Theme.barHeight * 1.5)
        active: bar.marea && bar.shown
        opacity: (bar.marea
            && !(ShellLayout.mareaSwitching && !ShellLayout.pendingMareaActive))
            ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.dur
                easing.type: Easing.OutCubic
            }
        }

        sourceComponent: Component {
            MareaVisualizer {
                anchors.fill: parent
            }
        }
    }

    Item {
        id: frame
        // Como el dock: oculta se desliza fuera de la pantalla por su borde
        // (no se encoge ni parpadea); revelada vuelve con la misma curva.
        readonly property int hideOffset:
            BarSmartHide.barOffset(bar.smartState, {
                barThickness: Theme.barHeight,
                shadowPad: Theme.shadowPad
            })
        // Horizontal: ocupa el ancho y crece en alto desde el filo. Vertical:
        // ocupa todo el alto y crece en ancho desde el filo lateral.
        x: bar.vertical
            ? (bar.atLeft ? -hideOffset : parent.width - width + hideOffset)
            : 0
        y: bar.vertical
            ? 0
            : (bar.atBottom
                ? parent.height - height + hideOffset
                : -hideOffset)
        width: bar.vertical
            ? bar.reveal * (Theme.barHeight + Theme.shadowPad)
            : parent.width
        height: bar.vertical
            ? parent.height
            : bar.reveal * (Theme.barHeight + Theme.shadowPad)
        clip: true
        opacity: bar.smartState === "hidden"
            ? 0 : (0.25 + 0.75 * bar.reveal)

        Behavior on x {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }

        Behavior on y {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }

        Behavior on opacity {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }
        // Centro de la barra visible. El frame incluye el aire de la sombra,
        // así que centrar los módulos en él los deja pegados al borde
        // interior en vez de en el centro de la barra.
        readonly property real barCenterX: bar.vertical
            ? (bar.atLeft
                ? bar.shapeEdgeInset + Theme.barHeight / 2
                : parent.width - bar.shapeEdgeInset - Theme.barHeight / 2)
            : parent.width / 2
        // Ancla en el centro de la barra: los anchors necesitan una línea de
        // anclaje, no un número.
        Item {
            id: barCenter
            x: frame.barCenterX
            width: 0
            height: 0
        }

        // Mismo problema en el eje vertical de la barra horizontal: el frame
        // mide barHeight + shadowPad, así que su centro queda 6 px del lado
        // interior. El centro real es el de la franja visible.
        readonly property real barCenterY: bar.vertical
            ? parent.height / 2
            : (bar.atBottom
                ? parent.height - bar.shapeEdgeInset - Theme.barHeight / 2
                : bar.shapeEdgeInset + Theme.barHeight / 2)
        Item {
            id: barCenterV
            y: frame.barCenterY
            width: 0
            height: 0
        }

        // Botón «Listo» del modo edición. Es una píldora táctil integrada en
        // el cromo de la barra: vive dentro de los carriles (reserva su hueco
        // en lugar de tapar módulos) y sólo se muestra mientras editMode está
        // activo. Al pulsarlo se cancela el arrastre y se sale del modo.
        component EditDoneButton: Rectangle {
            id: editDone
            signal activated()

            implicitWidth: bar.vertical
                ? Math.max(34, Math.min(36, Theme.barHeight - 4))
                : editDoneLabel.implicitWidth + 24
            implicitHeight: Math.max(34, Math.min(36, Theme.barHeight - 4))
            width: implicitWidth
            height: implicitHeight
            radius: Theme.roundness === 0 ? 0 : height / 2
            // El botón «Listo» conserva sus tokens directos y su contrato
            // táctil; no se sustituye por una superficie con Canvas.
            color: editDoneArea.containsMouse || editDoneArea.pressed
                ? Theme.chipHover : Theme.m3Primary
            border.width: editDoneArea.containsMouse ? 1 : 0
            border.color: Theme.m3Outline
            visible: BarLayout.editMode
            z: 120

            Behavior on color {
                ColorAnimation {
                    duration: Theme.durFast
                    easing.type: Easing.OutQuart
                }
            }

            Text {
                id: editDoneLabel
                anchors.centerIn: parent
                text: "Listo"
                color: editDoneArea.containsMouse || editDoneArea.pressed
                    ? Theme.m3OnSurface : Theme.m3OnPrimary
                font.family: Theme.fontUI
                font.pixelSize: bar.vertical ? 10 : 11
                font.weight: Font.DemiBold
            }

            MouseArea {
                id: editDoneArea
                anchors.fill: parent
                enabled: editDone.visible
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                preventStealing: true
                cursorShape: Qt.PointingHandCursor

                onPressed: {
                    bar.touchHide.stop();
                    bar.pointerLeft = false;
                    bar.pointerOnBar = true;
                }
                onClicked: function(mouse) {
                    mouse.accepted = true;
                    editDone.activated();
                }
            }
        }

        // Silueta de la barra: se declara una vez y la usan la sombra y la
        // superficie, así que las dos dibujan exactamente la misma forma.
        component GlassPath: ShapePath {
            readonly property int rt: Theme.radiusTop
            readonly property int rb: Theme.radius
            // Largo a lo largo del filo y grosor hacia dentro. Los da la
            // instancia: dentro del componente `parent` no resuelve al Shape.
            required property real len
            required property real thick

            // El trazado se dibuja siempre con el filo arriba (y = 0) y
            // el labio cóncavo. Llevarlo a cada borde es mapear los
            // puntos: abajo e izquierda son espejos (invierten el sentido
            // de los arcos); derecha es un giro que lo conserva.
            function px(x, y) {
                if (bar.atLeft)
                    return y;
                if (bar.atRight)
                    return thick - y;
                return x;
            }
            function py(x, y) {
                if (bar.atLeft || bar.atRight)
                    return x;
                if (bar.atBottom)
                    return thick - y;
                return y;
            }
            function inverse(value) {
                if (!bar.atLeft && !bar.atBottom)
                    return value;
                return value === PathArc.Clockwise
                    ? PathArc.Counterclockwise : PathArc.Clockwise;
            }

            startX: px(0, 0)
            startY: py(0, 0)

            // borde pegado al filo de la pantalla
            PathLine {
                x: px(len, 0)
                y: py(len, 0)
            }

            // primera esquina del filo: se vacía hacia dentro
            PathArc {
                x: px(len - rt, rt)
                y: py(len - rt, rt)
                radiusX: rt
                radiusY: rt
                direction: inverse(PathArc.Counterclockwise)
                useLargeArc: false
            }

            // lado opuesto al filo (derecho)
            PathLine {
                x: px(len - rt, thick - rb)
                y: py(len - rt, thick - rb)
            }

            // esquina opuesta al filo: convexa
            PathArc {
                x: px(len - rt - rb, thick)
                y: py(len - rt - rb, thick)
                radiusX: rb
                radiusY: rb
                direction: inverse(PathArc.Clockwise)
                useLargeArc: false
            }

            // borde opuesto a la pantalla
            PathLine {
                x: px(rt + rb, thick)
                y: py(rt + rb, thick)
            }

            // segunda esquina convexa
            PathArc {
                x: px(rt, thick - rb)
                y: py(rt, thick - rb)
                radiusX: rb
                radiusY: rb
                direction: inverse(PathArc.Clockwise)
                useLargeArc: false
            }

            // lado opuesto al filo (izquierdo)
            PathLine {
                x: px(rt, rt)
                y: py(rt, rt)
            }

            // segunda esquina del filo: se vacía hacia dentro
            PathArc {
                x: px(0, 0)
                y: py(0, 0)
                radiusX: rt
                radiusY: rt
                direction: inverse(PathArc.Counterclockwise)
                useLargeArc: false
            }
        }

        // Sombra de elevación: la misma configuración que usa el dock
        // (blurMax 32 y el desenfoque activo). Con el desenfoque apagado el
        // efecto dejaba su búfer de textura sin inicializar y al
        // reposicionar la barra aparecían bandas de color al final.
        MultiEffect {
            id: elevation
            source: bar.classicBar ? glass : barSurface
            x: bar.classicBar ? glass.x : barSurface.x
            y: bar.classicBar ? glass.y : barSurface.y
            width: bar.classicBar ? glass.width : barSurface.width
            height: bar.classicBar ? glass.height : barSurface.height
            // En Modo Marea no hay superficie ni sombra: el fondo se funde.
            opacity: bar.marea ? 0 : 1

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.dur
                    easing.type: Easing.OutQuart
                }
            }

            blurMax: 32
            // Algunos perfiles (ambxst-default, frutiger-aqua...) apagan la
            // sombra de la barra desde el propio perfil.
            shadowEnabled: Theme.barStyle.showShadow
            shadowColor: Theme.shadowColor
            shadowOpacity: Theme.shadowOpacity
            shadowBlur: Theme.shadowBlur
            // La sombra cae hacia dentro de la pantalla: hacia abajo cuando
            // la barra está arriba, hacia arriba cuando está abajo y hacia el
            // interior cuando está en un lateral.
            shadowHorizontalOffset: bar.atLeft
                ? Theme.shadowOffsetY
                : (bar.atRight ? -Theme.shadowOffsetY : 0)
            shadowVerticalOffset: bar.vertical
                ? 0
                : (bar.atBottom ? -Theme.shadowOffsetY : Theme.shadowOffsetY)
        }

        Shape {
            id: glass
            // El labio clásico sólo se muestra en perfiles con forma "lip" y
            // superficie sólida; el resto usa StyledSurface debajo.
            visible: bar.classicBar
            // Geometría del trazado: largo a lo largo del filo y grosor
            // hacia dentro.
            readonly property real pathLen: bar.vertical ? height : width
            readonly property real pathThick: bar.vertical ? width : height
            antialiasing: true   // suaviza el contorno de las curvas y el borde
            preferredRendererType: Shape.CurveRenderer   // curvas con AA de alta calidad
            // Horizontal: ocupa el ancho y deja el aire de la sombra a los
            // lados. Vertical: ocupa el alto completo y deja ese aire hacia
            // dentro de la pantalla.
            x: bar.vertical
                ? (bar.atLeft
                    ? bar.shapeEdgeInset
                    : parent.width - width - bar.shapeEdgeInset)
                : (bar.marea ? 0 : bar.sideMargin)
            y: bar.vertical ? 0 : (bar.atBottom
                ? parent.height - height - bar.shapeEdgeInset
                : bar.shapeEdgeInset)
            width: bar.vertical
                ? Theme.barHeight
                : (bar.marea ? parent.width
                    : parent.width - 2 * bar.sideMargin)
            height: bar.vertical ? parent.height : Theme.barHeight
            // El fondo de la barra desaparece en Modo Marea con fundido.
            opacity: bar.marea ? 0 : 1

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.dur
                    easing.type: Easing.OutQuart
                }
            }

            // La silueta la define el contraste de la superficie contra el
            // fondo; si el perfil pide borde o marco se dibuja con el trazo.
            GlassPath {
                len: glass.pathLen
                thick: glass.pathThick
                strokeWidth: bar.classicBar && bar.barBorderVisible
                    ? (bar.barSurfaceBorderWidth > 0
                        ? bar.barSurfaceBorderWidth : bar.barFrameBorderWidth)
                    : 0
                strokeColor: bar.barBorderVisible
                    ? bar.barBorderColor : "transparent"
                // Superficie del perfil (color base de la parada sólida).
                fillColor: bar.barBaseColor
            }
        }

        // Superficie del perfil activo para formas contenidas/píldora o
        // texturas con degradado/halftone. La dibuja el MultiEffect como
        // fuente (igual que las tarjetas de SecondMenu): oculta aquí para no
        // duplicarla ni dejar halos en las esquinas.
        StyledSurface {
            id: barSurface
            visible: false
            variant: "bar"
            radius: bar.barRadius
            showBorder: bar.barBorderVisible
            // Con labio, StyledSurface traza el borde siguiendo la silueta
            // cóncava; si el perfil pide marco sin borde propio se usa su
            // grosor, igual que hacía el trazo de GlassPath.
            borderWidth: bar.lipSurface
                ? (bar.barSurfaceBorderWidth > 0
                    ? bar.barSurfaceBorderWidth
                    : (Theme.barStyle.frame === true
                        ? bar.barFrameBorderWidth : -1))
                : -1
            borderColor: bar.lipSurface ? bar.barBorderColor : "transparent"
            lip: bar.lipSurface
            lipSide: bar.position
            x: glass.x
            y: glass.y
            width: glass.width
            height: glass.height
        }

        // Marco de borde para perfiles que lo piden sin borde propio en la
        // superficie (Caelestiax, GNOME).
        Rectangle {
            id: barFrame
            visible: bar.barFrameOverlay && !bar.marea
            x: barSurface.x
            y: barSurface.y
            width: barSurface.width
            height: barSurface.height
            radius: bar.barRadius
            color: "transparent"
            border.width: bar.barFrameBorderWidth
            border.color: bar.barBorderColor
            antialiasing: true
        }

        Loader {
            id: horizontalContent
            anchors.fill: parent
            active: !bar.vertical
            sourceComponent: Component {
                    Item {
                        id: horizontalBar
                        anchors.fill: parent
                        property var tray: null
                        property var moduleSlots: []
                        property bool placementPending: false
                        property string dragModuleId: ""
                        property real dragPointerX: 0
                        property real dragPointerY: 0
                        property string dragTargetLane: ""
                        property int dragTargetIndex: 0
                        property bool notificationOnRight: true
                        property real notificationEdgeX: 0
                        property int notificationMaxWidth: 0
                        readonly property real notificationCenterY: barCenterV.y
                        readonly property real mediaChipMaxWidth:
                            Math.min(320, Math.max(0, Math.round(bar.width * 0.16)))

                        function moduleAllowedInLane(id, lane) {
                            if (id === "activeWindow")
                                return !bar.tightHorizontal
                                    && String(bar.activeWindowAppId || "").length > 0;
                            if (id === "workspaces")
                                return !bar.extremeHorizontal;
                            if (id === "resources")
                                return lane !== "right" || bar.width >= 1080;
                            return true;
                        }

                        function laneModel(lane) {
                            const source = lane === "left" ? BarLayout.leftModules
                                : (lane === "center" ? BarLayout.centerModules
                                    : BarLayout.rightModules);
                            const list = source || [];
                            const out = [];
                            for (let i = 0; i < list.length; ++i) {
                                const id = String(list[i] || "");
                                if (moduleAllowedInLane(id, lane))
                                    out.push(id);
                            }
                            return out;
                        }

                        readonly property var leftModel: laneModel("left")
                        readonly property var centerModel: laneModel("center")
                        readonly property var rightModel: laneModel("right")
                        readonly property real leftEnd:
                            leftCluster.x + leftCluster.width
                        readonly property real rightStart:
                            rightCluster.x
                        readonly property real centerBandWidth:
                            Math.max(0, rightStart - leftEnd - 24)
                        // Hueco real que queda para el dock integrado en la
                        // misma línea, entre los carriles izquierdo y derecho.
                        readonly property real inlineDockRoom:
                            BarDockFusion.inlineRoom(leftEnd + 12,
                                rightStart - 12, centerModules.width, 12)
                        readonly property bool compactClock:
                            bar.compactBar || bar.tightHorizontal
                            || centerBandWidth < 340

                        function centerClockSlot() {
                            const model = centerModel || [];
                            for (let i = 0; i < moduleSlots.length; ++i) {
                                const slot = moduleSlots[i];
                                if (!slot || slot.lane !== "center"
                                        || slot.moduleId !== "clock"
                                        || !slot.loaded || slot.width <= 0)
                                    continue;
                                if (model.indexOf("clock") >= 0)
                                    return slot;
                            }
                            return null;
                        }

                        function centerLaneX() {
                            if (bar.fusedWithDock) {
                                return BarDockFusion.inlineCenterX(
                                    leftEnd, rightStart, centerCluster.width, 12);
                            }
                            const clockSlot = centerClockSlot();
                            return BarConfig.centerLaneX(
                                width,
                                centerCluster.width,
                                clockSlot ? clockSlot.x : 0,
                                clockSlot ? clockSlot.width : 0,
                                clockSlot !== null);
                        }

                        function moduleComponent(id) {
                            switch (String(id || "")) {
                            case "launcher": return hLauncher;
                            case "workspaces": return hWorkspaces;
                            case "activeWindow": return hActiveWindow;
                            case "updates": return hUpdates;
                            case "clock": return hClock;
                            case "media": return hMedia;
                            case "resources": return hResources;
                            case "tray": return hTray;
                            case "network": return hNetwork;
                            case "battery": return hBattery;
                            case "powerProfile": return hPowerProfile;
                            case "bluetooth": return hBluetooth;
                            case "mic": return hMic;
                            case "volume": return hVolume;
                            case "quickSettings": return hQuickSettings;
                            case "power": return hPower;
                            }
                            return null;
                        }

                        function registerSlot(slot) {
                            if (!slot)
                                return;
                            if (moduleSlots.indexOf(slot) < 0)
                                moduleSlots = moduleSlots.concat([slot]);
                            if (slot.moduleId === "tray")
                                tray = slot.loaded;
                            moduleLayoutChanged();
                        }

                        function unregisterSlot(slot) {
                            const index = moduleSlots.indexOf(slot);
                            if (index >= 0) {
                                const next = moduleSlots.slice();
                                next.splice(index, 1);
                                moduleSlots = next;
                            }
                            if (slot && slot.moduleId === "tray"
                                    && tray === slot.loaded)
                                tray = null;
                            moduleLayoutChanged();
                        }

                        function moduleLayoutChanged() {
                            if (placementPending)
                                return;
                            placementPending = true;
                            Qt.callLater(function() {
                                placementPending = false;
                                updateNotificationPlacement();
                            });
                        }

                        function slotRect(slot) {
                            if (!slot || !slot.loaded)
                                return null;
                            const pos = slot.mapToItem(horizontalBar, 0, 0);
                            return { x: pos.x, y: pos.y, w: slot.width,
                                h: slot.height };
                        }

                        // Coloca el chip de notificación junto al reloj sin
                        // meterlo en la fila de layout: el reloj no se mueve.
                        // Se elige el lado con más hueco libre y el ancho se
                        // limita al espacio hasta el siguiente módulo, así
                        // nunca tapa al reloj ni a los demás módulos.
                        function updateNotificationPlacement() {
                            let clockSlot = null;
                            for (let i = 0; i < moduleSlots.length; ++i) {
                                const candidate = moduleSlots[i];
                                if (candidate && candidate.moduleId === "clock"
                                        && candidate.loaded
                                        && candidate.width > 0) {
                                    clockSlot = candidate;
                                    break;
                                }
                            }
                            if (!clockSlot) {
                                notificationOnRight = true;
                                notificationEdgeX = width / 2;
                                notificationMaxWidth = 0;
                                return;
                            }
                            const cr = slotRect(clockSlot);
                            const gap = 8;
                            let leftLimit = bar.edgeMargin;
                            let rightLimit = width - bar.edgeMargin;
                            for (let i = 0; i < moduleSlots.length; ++i) {
                                const slot = moduleSlots[i];
                                if (!slot || slot === clockSlot || !slot.loaded
                                        || slot.width <= 0
                                        || slot.loaded.visible === false)
                                    continue;
                                const r = slotRect(slot);
                                if (!r || r.w <= 0)
                                    continue;
                                if (r.x + r.w <= cr.x + 1)
                                    leftLimit = Math.max(leftLimit,
                                        r.x + r.w + gap);
                                else if (r.x >= cr.x + cr.w - 1)
                                    rightLimit = Math.min(rightLimit,
                                        r.x - gap);
                            }
                            const leftSpace = Math.max(0,
                                cr.x - gap - leftLimit);
                            const rightSpace = Math.max(0,
                                rightLimit - (cr.x + cr.w + gap));
                            notificationOnRight = rightSpace >= leftSpace;
                            notificationMaxWidth = Math.min(260,
                                Math.max(0, Math.floor(notificationOnRight
                                    ? rightSpace : leftSpace)));
                            notificationEdgeX = notificationOnRight
                                ? cr.x + cr.w + gap
                                : cr.x - gap;
                        }

                        function laneAtPoint(px) {
                            const lanes = [
                                { id: "left", item: leftCluster },
                                { id: "center", item: centerCluster },
                                { id: "right", item: rightCluster }
                            ];
                            for (let i = 0; i < lanes.length; ++i) {
                                const lane = lanes[i];
                                if (!lane.item || lane.item.width <= 0)
                                    continue;
                                const pos = lane.item.mapToItem(
                                    horizontalBar, 0, 0);
                                if (px >= pos.x - 10
                                        && px <= pos.x + lane.item.width + 10)
                                    return lane.id;
                            }
                            if (px < width * 0.34)
                                return "left";
                            if (px > width * 0.66)
                                return "right";
                            return "center";
                        }

                        function indexForDrop(laneId, px) {
                            const entries = [];
                            for (let i = 0; i < moduleSlots.length; ++i) {
                                const slot = moduleSlots[i];
                                if (!slot || slot.lane !== laneId
                                        || !slot.loaded
                                        || slot.moduleId === dragModuleId
                                        || slot.width <= 0)
                                    continue;
                                const r = slotRect(slot);
                                if (r && r.w > 1)
                                    entries.push({ x: r.x, w: r.w });
                            }
                            entries.sort(function(a, b) {
                                return a.x - b.x;
                            });
                            let count = 0;
                            for (let i = 0; i < entries.length; ++i) {
                                if (px > entries[i].x + entries[i].w / 2)
                                    count++;
                            }
                            return count;
                        }

                        function startModuleDrag(slot, point) {
                            if (!slot || !slot.moduleId)
                                return;
                            dragModuleId = slot.moduleId;
                            dragPointerX = point.x;
                            dragPointerY = point.y;
                            dragTargetLane = slot.lane;
                            dragTargetIndex = indexForDrop(
                                slot.lane, point.x);
                        }

                        function updateModuleDrag(point) {
                            if (!dragModuleId)
                                return;
                            dragPointerX = point.x;
                            dragPointerY = point.y;
                            dragTargetLane = laneAtPoint(point.x);
                            dragTargetIndex = indexForDrop(
                                dragTargetLane, point.x);
                        }

                        function finishModuleDrag(point) {
                            if (!dragModuleId)
                                return;
                            updateModuleDrag(point);
                            const id = dragModuleId;
                            const lane = dragTargetLane;
                            const index = dragTargetIndex;
                            dragModuleId = "";
                            if (id && lane)
                                BarLayout.placeModule(id, lane, index);
                        }

                        function cancelModuleDrag() {
                            dragModuleId = "";
                            dragTargetLane = "";
                            dragTargetIndex = 0;
                            dragPointerX = 0;
                            dragPointerY = 0;
                            for (let i = 0; i < moduleSlots.length; ++i) {
                                const slot = moduleSlots[i];
                                if (slot && slot.dragging)
                                    slot.dragging = false;
                            }
                        }

                        Component.onCompleted: moduleLayoutChanged()
                        onWidthChanged: moduleLayoutChanged()

                        Connections {
                            target: BarLayout
                            function onLeftModulesChanged() {
                                horizontalBar.moduleLayoutChanged();
                            }
                            function onCenterModulesChanged() {
                                horizontalBar.moduleLayoutChanged();
                            }
                            function onRightModulesChanged() {
                                horizontalBar.moduleLayoutChanged();
                            }
                            function onEditModeChanged() {
                                if (!BarLayout.editMode)
                                    horizontalBar.cancelModuleDrag();
                                horizontalBar.moduleLayoutChanged();
                            }
                        }

                        // Centro visible de la franja: los grupos se anclan a un
                        // hermano dentro de este componente (los anchors no
                        // cruzan a los hermanos del Loader).
                        Item {
                            id: barCenterV
                            y: bar.atBottom
                                ? parent.height - bar.shapeEdgeInset
                                    - Theme.barHeight / 2
                                : bar.shapeEdgeInset + Theme.barHeight / 2
                            width: 0
                            height: 0
                        }

                        // ── Carril izquierdo ─────────────────────────────────
                        Row {
                            id: leftCluster
                            visible: !bar.vertical
                            spacing: 10
                            anchors {
                                left: parent.left; leftMargin: bar.edgeMargin
                                verticalCenter: barCenterV.verticalCenter
                            }

                            Repeater {
                                model: horizontalBar.leftModel
                                delegate: BarModuleSlot {
                                    required property string modelData
                                    host: horizontalBar
                                    lane: "left"
                                    moduleId: modelData
                                    source: horizontalBar.moduleComponent(modelData)
                                    editing: BarLayout.editMode
                                    opacity: editing ? 0.55 : 1
                                }
                            }
                        }

                        // ── Carril central (reloj centrado por defecto) ─────
                        Row {
                            id: centerCluster
                            visible: !bar.vertical
                            spacing: 12
                            x: Math.round(horizontalBar.centerLaneX())
                            anchors {
                                verticalCenter: barCenterV.verticalCenter
                            }

                            Row {
                                id: centerModules
                                visible: horizontalBar.centerModel.length > 0
                                spacing: 8

                                Repeater {
                                    model: horizontalBar.centerModel
                                    delegate: BarModuleSlot {
                                        required property string modelData
                                        host: horizontalBar
                                        lane: "center"
                                        moduleId: modelData
                                        source: horizontalBar.moduleComponent(modelData)
                                        editing: BarLayout.editMode
                                        opacity: editing ? 0.55 : 1
                                    }
                                }
                            }

                            // Dock integrado en la misma línea de la barra.
                            Loader {
                                id: centerDock
                                active: bar.fusedWithDock
                                visible: active
                                width: item ? item.implicitWidth : 0
                                height: item ? item.implicitHeight : 0
                                sourceComponent: Component {
                                    IntegratedDock {
                                        vertical: false
                                        placement: bar.position
                                        windowAppIds: bar.windowAppIds
                                        activeAppId: bar.activeWindowAppId
                                        menuState: bar.trayMenuState
                                        barScreen: bar.screen
                                        maxLength: horizontalBar.inlineDockRoom
                                        onMusicRequested: bar.openMusicMenu()
                                        onSwipeRequested: function(direction) {
                                            bar.performSwipe(direction);
                                        }
                                    }
                                }
                            }
                        }

                        // ── Carril derecho ──────────────────────────────────
                        Row {
                            id: rightCluster
                            visible: !bar.vertical
                            spacing: 4
                            anchors {
                                right: parent.right; rightMargin: bar.edgeMargin
                                verticalCenter: barCenterV.verticalCenter
                            }

                            Repeater {
                                model: horizontalBar.rightModel
                                delegate: BarModuleSlot {
                                    required property string modelData
                                    host: horizontalBar
                                    lane: "right"
                                    moduleId: modelData
                                    source: horizontalBar.moduleComponent(modelData)
                                    editing: BarLayout.editMode
                                    opacity: editing ? 0.55 : 1
                                }
                            }

                            // Hueco reservado para «Listo» al final del carril
                            // derecho: al aparecer empuja los módulos hacia
                            // dentro sin cubrirlos ni salirse de la máscara.
                            Item {
                                visible: BarLayout.editMode
                                width: visible ? horizontalEditDone.implicitWidth : 0
                                height: visible ? Theme.barHeight : 0
                                z: 120

                                EditDoneButton {
                                    id: horizontalEditDone
                                    anchors.centerIn: parent
                                    onActivated: bar.finishBarEdit()
                                }
                            }
                        }

                        // La notificación se dibuja junto al reloj, fuera de
                        // la fila de layout: no desplaza el reloj ni tapa
                        // otros módulos (su ancho se limita al hueco libre).
                        NotificationChip {
                            id: notificationChip
                            z: 40
                            maxWidth: horizontalBar.notificationMaxWidth
                            server: bar.notificationServer
                            suppressed: bar.quickState
                                ? bar.quickState.doNotDisturb : false
                            x: Math.round(horizontalBar.notificationOnRight
                                ? horizontalBar.notificationEdgeX
                                : horizontalBar.notificationEdgeX - width)
                            y: Math.round(horizontalBar.notificationCenterY
                                - height / 2)
                        }

                        // Fantasma del módulo mientras se arrastra.
                        Rectangle {
                            visible: horizontalBar.dragModuleId !== ""
                            x: Math.round(horizontalBar.dragPointerX - width / 2)
                            y: Math.round(horizontalBar.dragPointerY - height / 2)
                            width: dragGhostLabel.implicitWidth + 24
                            height: 28
                            radius: 14
                            color: Theme.m3Primary
                            z: 80

                            Text {
                                id: dragGhostLabel
                                anchors.centerIn: parent
                                text: BarConfig.moduleLabel(
                                    horizontalBar.dragModuleId)
                                color: Theme.m3OnPrimary
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                        }

                        // Componentes de cada módulo (el mismo set sirve en
                        // cualquier carril).
                        Component {
                            id: hLauncher
                            LauncherButton {
                                onActivated: bar.openAppMenu()
                                onWallpaperRequested: bar.openAppMenu("wallpapers")
                            }
                        }

                        Component {
                            id: hWorkspaces
                            Workspaces {
                                vertical: false
                                allowed: true
                                screenName: bar.screen ? bar.screen.name : ""
                                service: bar.workspacesService
                            }
                        }

                        Component {
                            id: hActiveWindow
                            ActiveWindow {
                                allowed: true
                                appId: bar.activeWindowAppId
                                compact: bar.compactBar || bar.tightHorizontal
                                tight: bar.narrowBar || bar.tightHorizontal
                            }
                        }

                        Component {
                            id: hUpdates
                            UpdateChip {
                                allowed: BarLayout.isVisible("updates")
                                roomAvailable: true
                                onActivated: bar.openSecondMenu("configs")
                            }
                        }

                        Component {
                            id: hClock
                            Clock {
                                compact: horizontalBar.compactClock
                                tipAbove: bar.atBottom
                                barAtLeft: bar.atLeft
                                barScreen: bar.screen
                                onActivated: bar.openSecondMenu()
                            }
                        }

                        Component {
                            id: hMedia
                            MediaChip {
                                allowed: BarLayout.isVisible("media")
                                maxWidth: horizontalBar.mediaChipMaxWidth
                            }
                        }

                        Component {
                            id: hResources
                            ResourceMonitor {
                                tipAbove: bar.atBottom
                                barScreen: bar.screen
                                cpu: bar.cpuUsage
                                ram: bar.ramUsage
                                gpu: bar.gpuUsage
                                swap: bar.swapUsage
                                network: bar.networkUsage
                                temperature: bar.resources
                                    ? bar.resources.temperature : 0
                                resources: bar.resources
                                onActivated: bar.openSecondMenu("sistema")
                            }
                        }

                        Component {
                            id: hTray
                            Tray {
                                shown: true
                                maxWidth: bar.width < 1100 ? 140 : 220
                                barScreen: bar.screen
                                trayMenuState: bar.trayMenuState
                                menusAbove: bar.atBottom
                            }
                        }

                        Component {
                            id: hNetwork
                            Network {
                                onActivated: bar.openSecondMenu("rapidas")
                            }
                        }

                        Component {
                            id: hBattery
                            BatteryIndicator {
                                vertical: false
                                tipAbove: bar.atBottom
                                barAtLeft: bar.atLeft
                                barScreen: bar.screen
                                onActivated: bar.openSecondMenu("rapidas")
                            }
                        }

                        Component {
                            id: hPowerProfile
                            PowerProfile {}
                        }

                        Component {
                            id: hBluetooth
                            BluetoothIndicator {}
                        }

                        Component {
                            id: hMic
                            MicVolume {
                                onSettingsRequested: bar.openSecondMenu("rapidas")
                            }
                        }

                        Component {
                            id: hVolume
                            Volume {
                                onSettingsRequested: bar.openSecondMenu("rapidas")
                            }
                        }

                        Component {
                            id: hQuickSettings
                            QuickSettingsButton {
                                onActivated: bar.openSecondMenu("rapidas")
                            }
                        }

                        Component {
                            id: hPower
                            PowerButton {
                                onActivated: bar.openPowerMenu()
                            }
                        }
                    }
                }
            }
        Loader {
            id: verticalContent
            anchors.fill: parent
            active: bar.vertical
            sourceComponent: Component {
                Item {
                    anchors.fill: parent
                    property alias trayV: trayV
                    Item {
                        id: barCenter
                        x: frame.barCenterX
                        width: 0
                        height: 0
                    }

                        // ── Barra vertical: tres grupos apilados ──────────────────
                        // Arriba selector + escritorios + ventana activa; al centro
                        // actualización + reloj + aviso + medio; al pie recursos,
                        // bandeja e iconos de estado. Sólo existe en los laterales.
                        // Los tres grupos usan ColumnLayout y no Column: con una
                        // Column, el ancho del grupo lo definía el hijo más ancho, así
                        // que al desplegarse la bandeja el grupo se re-anchuraba y sus
                        // hijos, alineados al borde izquierdo, se iban de lado. Aquí el
                        // ancho es fijo y cada hijo se centra en la barra.
                        ColumnLayout {
                            id: verticalTop
                            visible: bar.vertical
                            width: Theme.barHeight
                            anchors {
                                top: parent.top; topMargin: bar.verticalEndMargin
                                horizontalCenter: barCenter.horizontalCenter
                            }
                            spacing: 14

                            LauncherButton {
                                id: launcherV
                                visible: BarLayout.isVisible("launcher")
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                onActivated: bar.openAppMenu()
                                onWallpaperRequested: bar.openAppMenu("wallpapers")
                            }

                            Workspaces {
                                id: workspacesV
                                visible: BarLayout.isVisible("workspaces")
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                vertical: true
                                screenName: bar.screen ? bar.screen.name : ""
                                service: bar.workspacesService
                            }

                            ActiveWindow {
                                id: activeWindowV
                                visible: BarLayout.isVisible("activeWindow")
                                    && activeWindowV.appId !== ""
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                vertical: true
                                appId: bar.activeWindowAppId
                                compact: bar.compactBar
                                tight: bar.narrowBar
                            }
                        }

                        ColumnLayout {
                            id: verticalCenter
                            visible: bar.vertical
                            width: Theme.barHeight
                            anchors {
                                horizontalCenter: barCenter.horizontalCenter
                                verticalCenter: parent.verticalCenter
                            }
                            spacing: 8

                            UpdateChip {
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                vertical: true
                                allowed: BarLayout.isVisible("updates")
                                onActivated: bar.openSecondMenu("configs")
                            }
                            Clock {
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                visible: BarLayout.isVisible("clock")
                                vertical: true
                                tipAbove: false
                                barAtLeft: bar.atLeft
                                barScreen: bar.screen
                                compact: bar.compactBar
                                onActivated: bar.openSecondMenu()
                            }
                            NotificationChip {
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                server: bar.notificationServer
                                suppressed: bar.quickState
                                    ? bar.quickState.doNotDisturb : false
                                vertical: true
                            }
                            MediaChip {
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                vertical: true
                                allowed: BarLayout.isVisible("media")
                            }

                            Loader {
                                id: verticalDock
                                active: bar.fusedWithDock
                                visible: active
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: item ? item.implicitWidth : 0
                                Layout.preferredHeight: item ? item.implicitHeight : 0
                                sourceComponent: Component {
                                    IntegratedDock {
                                        vertical: true
                                        placement: bar.position
                                        windowAppIds: bar.windowAppIds
                                        activeAppId: bar.activeWindowAppId
                                        menuState: bar.trayMenuState
                                        barScreen: bar.screen
                                        maxLength: Math.round((bar.screen
                                            ? bar.screen.height : 1080) * 0.22)
                                        onMusicRequested: bar.openMusicMenu()
                                        onSwipeRequested: function(direction) {
                                            bar.performSwipe(direction);
                                        }
                                    }
                                }
                            }
                        }

                        // El pie de la barra vertical se ancla por dentro en vez de
                        // fluir en una columna: los iconos de sistema quedan pegados al
                        // borde inferior, la bandeja crece hacia arriba desde encima de
                        // ellos y los anillos se apoyan sobre la bandeja. Así, al
                        // plegar, el borde inferior de la bandeja no se mueve y el
                        // grupo no se recompone: nada se va de lado.
                        ColumnLayout {
                            id: verticalStatusIcons
                            visible: bar.vertical
                            width: Theme.barHeight
                            anchors {
                                bottom: parent.bottom; bottomMargin: bar.verticalEndMargin
                                horizontalCenter: barCenter.horizontalCenter
                            }
                            spacing: 4

                            Repeater {
                                model: BarLayout.statusModules
                                delegate: Loader {
                                    required property string modelData
                                    Layout.fillWidth: false
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 26
                                    sourceComponent: bar.statusComponent(modelData)
                                }
                            }

                            // En vertical «Listo» también reserva su hueco al
                            // pie, centrado en el grosor de la barra.
                            Item {
                                visible: BarLayout.editMode && bar.vertical
                                implicitWidth: visible
                                    ? verticalEditDone.implicitWidth : 0
                                implicitHeight: visible
                                    ? verticalEditDone.implicitHeight : 0
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: implicitWidth
                                Layout.preferredHeight: implicitHeight
                                z: 120

                                EditDoneButton {
                                    id: verticalEditDone
                                    anchors.centerIn: parent
                                    onActivated: bar.finishBarEdit()
                                }
                            }
                        }

                        Tray {
                            id: trayV
                            shown: bar.vertical && BarLayout.isVisible("tray")
                            maxWidth: 220
                            vertical: true
                            barAtLeft: bar.atLeft
                            barScreen: bar.screen
                            trayMenuState: bar.trayMenuState
                            menusAbove: true
                            anchors {
                                bottom: verticalStatusIcons.top; bottomMargin: 16
                                horizontalCenter: barCenter.horizontalCenter
                            }
                        }

                        ResourceMonitor {
                            id: resourceMonitorV
                            visible: bar.vertical && opacity > 0
                            vertical: true
                            barAtLeft: bar.atLeft
                            barScreen: bar.screen
                            cpu: bar.cpuUsage
                            ram: bar.ramUsage
                            gpu: bar.gpuUsage
                            swap: bar.swapUsage
                            network: bar.networkUsage
                            temperature: bar.resources ? bar.resources.temperature : 0
                            resources: bar.resources
                            tipAbove: false
                            // En vertical la bandeja desplegada crece bajo los anillos y
                            // los empujaría fuera de la barra: se apartan mientras esté
                            // abierta.
                            readonly property bool ringsShown: trayV.collapsed && BarLayout.isVisible("resources") && !bar.shortVertical
                            opacity: ringsShown ? 1 : 0
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.durFast + 60
                                    easing.type: Easing.OutQuart
                                }
                            }
                            onActivated: bar.openSecondMenu("sistema")
                            anchors {
                                bottom: trayV.top; bottomMargin: 16
                                horizontalCenter: barCenter.horizontalCenter
                            }
                        }
                }
            }
        }
        }


    // Barreras modales a los lados de la bandeja: mientras hay un menú
    // abierto, un clic en el resto de la barra lo cierra. La fila de la
    // bandeja queda libre para que un clic en otro icono cierre el menú
    // actual y abra el nuevo en el mismo clic.
    MouseArea {
        x: hitArea.x
        y: hitArea.y
        width: bar.vertical
            ? hitArea.width
            : Math.max(0, bar.activeTray.mapToItem(hitArea, 0, 0).x)
        height: bar.vertical
            ? Math.max(0, bar.activeTray.mapToItem(hitArea, 0, 0).y)
            : hitArea.height
        z: 100
        enabled: bar.trayMenuState !== null && bar.trayMenuState.active !== null
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: bar.closeTrayMenu()
    }

    MouseArea {
        x: bar.vertical
            ? hitArea.x
            : hitArea.x + bar.activeTray.mapToItem(hitArea, 0, 0).x
                + bar.activeTray.width
        y: bar.vertical
            ? hitArea.y + bar.activeTray.mapToItem(hitArea, 0, 0).y
                + bar.activeTray.height
            : hitArea.y
        width: bar.vertical
            ? hitArea.width
            : Math.max(0, hitArea.width
                - bar.activeTray.mapToItem(hitArea, 0, 0).x
                - bar.activeTray.width)
        height: bar.vertical
            ? Math.max(0, hitArea.height
                - bar.activeTray.mapToItem(hitArea, 0, 0).y
                - bar.activeTray.height)
            : hitArea.height
        z: 100
        enabled: bar.trayMenuState !== null && bar.trayMenuState.active !== null
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: bar.closeTrayMenu()
    }

    // El menú de bandeja es un xdg_popup hijo de esta barra: KWin ya lo
    // descarta al pulsar fuera y sus entradas reciben hover/clic. La antigua
    // capa modal a pantalla completa se mapeaba POR ENCIMA del popup y se
    // comía su hover y sus clics: los menús de Steam/Vesktop aparecían y
    // desaparecían sin poder pulsar nada. Las dos barreras de la propia barra
    // (arriba) siguen cerrando el menú al pulsar otro icono de la barra.

    Loader {
        // El menu se monta al abrir y se destruye al cerrar: mantener las
        // tres ventanas vivas en cada barra costaba decenas de MB. PowerMenu
        // usa `armed` para conservar la animacion de entrada aunque el
        // componente nazca ya abierto.
        active: bar.powerMenuState !== null
            && (bar.powerMenuState.opened || bar.powerMenuState.closing)
            && bar.powerMenuState.activeScreen === bar.modelData
        sourceComponent: PowerMenu {
            screen: bar.screen
            menuScreen: bar.modelData
            menuState: bar.powerMenuState
        }
    }

    Loader {
        active: bar.appMenuState !== null
            && (bar.appMenuState.opened || bar.appMenuState.closing)
            && bar.appMenuState.activeScreen === bar.modelData
        sourceComponent: AppMenu {
            screen: bar.screen
            menuScreen: bar.modelData
            menuState: bar.appMenuState
            clipboardHistory: bar.clipboardHistory
        }
    }

    Loader {
        active: bar.secondMenuState !== null
            && (bar.secondMenuState.opened || bar.secondMenuState.closing)
            && bar.secondMenuState.activeScreen === bar.modelData
        sourceComponent: SecondMenu {
            screen: bar.screen
            menuScreen: bar.modelData
            menuState: bar.secondMenuState
            notificationHistory: bar.notificationHistory
            quickState: bar.quickState
            musicSettings: bar.musicSettings
            cpuUsage: bar.cpuUsage
            ramUsage: bar.ramUsage
            gpuUsage: bar.gpuUsage
            swapUsage: bar.swapUsage
            networkUsage: bar.networkUsage
            temperature: bar.resources ? bar.resources.temperature : 0
            cpuModel: bar.resources ? bar.resources.cpuModel : ""
            metricSamples: bar.resources ? bar.resources.samples : []
            resources: bar.resources
            onPowerRequested: bar.openPowerMenu()
        }
    }
    // Componentes reutilizables para los carriles configurables de la barra
    // horizontal: el Repeater de cada carril elige uno por id de módulo.
    Component {
        id: launcherComponent
        LauncherButton {
            onActivated: bar.openAppMenu()
            onWallpaperRequested: bar.openAppMenu("wallpapers")
        }
    }

    Component {
        id: workspacesComponent
        Workspaces {
            vertical: false
            allowed: !bar.extremeHorizontal
            screenName: bar.screen ? bar.screen.name : ""
            service: bar.workspacesService
        }
    }

    Component {
        id: activeWindowComponent
        ActiveWindow {
            allowed: !bar.tightHorizontal
            appId: bar.activeWindowAppId
            compact: bar.compactBar || bar.tightHorizontal
            tight: bar.narrowBar || bar.tightHorizontal
        }
    }

    Component {
        id: statusNetworkComponent
        Network {
            onActivated: bar.openSecondMenu("rapidas")
        }
    }

    Component {
        id: statusBatteryComponent
        BatteryIndicator {
            vertical: bar.vertical
            tipAbove: bar.vertical ? false : bar.atBottom
            barAtLeft: bar.atLeft
            barScreen: bar.screen
            onActivated: bar.openSecondMenu("rapidas")
        }
    }

    Component {
        id: statusPowerProfileComponent
        PowerProfile {}
    }

    Component {
        id: statusBluetoothComponent
        BluetoothIndicator {}
    }

    Component {
        id: statusMicComponent
        MicVolume {
            onSettingsRequested: bar.openSecondMenu("rapidas")
        }
    }

    Component {
        id: statusVolumeComponent
        Volume {
            onSettingsRequested: bar.openSecondMenu("rapidas")
        }
    }

    Component {
        id: statusQuickSettingsComponent
        QuickSettingsButton {
            onActivated: bar.openSecondMenu("rapidas")
        }
    }

    Component {
        id: statusPowerComponent
        PowerButton {
            onActivated: bar.openPowerMenu()
        }
    }

    Item { id: trayFallback; visible: false; width: 0; height: 0 }
}

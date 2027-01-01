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
    property var windowAppIds: []
    // Barra dock: la barra absorbe lanzador, apps, música, reloj/avisos y
    // bandeja en una sola pieza. El dock independiente desaparece mientras
    // dura el modo (ShellLayout.dockScreens devuelve vacío).
    readonly property bool barDock: ShellLayout.barDockActive
    // La Barra dock horizontal respira 2 px más arriba y abajo que la
    // barra normal (44 frente a 40): los elementos interiores no quedan
    // pegados a los filos. En vertical el grosor no se toca —ahí el aire
    // extra va en los extremos— y la barra normal y el dock tampoco.
    readonly property int thickness: bar.barDock && !bar.vertical
        ? Theme.barHeight + 4 : Theme.barHeight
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

    readonly property var activeTrayMenu: trayMenuState ? trayMenuState.active : null

    // En pantallas angostas (por ejemplo el monitor vertical de 1080 px) los
    // seis anillos no caben entre el reloj y la bandeja sin tapar el reloj.
    // Se ocultan ahí; la bandeja conserva su sitio y el resto sigue igual.
    readonly property bool compactBar: bar.screen ? bar.screen.width < 1400 : false

    function closeTrayMenu() {
        if (!activeTrayMenu)
            return;
        const top = typeof activeTrayMenu.topMenu === "function"
            ? activeTrayMenu.topMenu()
            : activeTrayMenu;
        top.close();
    }

    function openAppMenu() {
        closeTrayMenu();
        if (!appMenuState)
            return;
        if (secondMenuState && secondMenuState.opened)
            secondMenuState.close();
        if (appMenuState.opened) {
            appMenuState.close();
            return;
        }
        appMenuState.open(bar.screen);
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
        if (secondMenuState.opened
                && secondMenuState.category === "musica") {
            secondMenuState.close();
            return;
        }
        secondMenuState.open(bar.screen, "musica");
    }

    // Apps del dock compartido con la Barra dock. Vive aquí para que cada
    // pantalla tenga su propia lectura de dock.json y resolución de ventanas.
    DockApps {
        id: barDockApps
        activeAppId: bar.activeWindowAppId
        windowAppIds: bar.windowAppIds
    }

    readonly property bool barDockPopupOpen:
        (barDockHorizontal.item && barDockHorizontal.item.popupOpen)
            || (barDockVertical.item && barDockVertical.item.popupOpen)
    readonly property var barDockAppsApi: barDockApps

    // Barra FLOTANTE: no abarca todo el ancho. Márgenes laterales simétricos
    // => queda centrada y pegada al borde elegido (de ahí "nace"). El ancho
    // lo da ShellLayout.effectiveBarWidth (0.88 normal; 1.0 en Modo Marea).
    // En el modo Completo el margen es el aire elegido (0 = exactamente de
    // lado a lado; 5/10/15/20/30 = una separación mínima del filo).
    readonly property int sideMargin: ShellLayout.barFullWidth
        ? ShellLayout.barFullWidthGap
        : Math.round(((screen ? screen.width : 1920) * (1 - ShellLayout.effectiveBarWidth)) / 2)
    // Modo Marea: barra a todo el ancho y fondo transparente para que se vea
    // el visualizador que va detrás.
    readonly property bool marea: ShellLayout.mareaActive
    // Estilo Cápsula: rectángulo redondeado común con el dock. El modo
    // Marea conserva su barra de fondo transparente (sin cápsula visible).
    readonly property bool capsule: ShellLayout.shellCapsule && !bar.marea
    // Islas: la cápsula se divide en capsulitas por grupos, también en
    // Barra dock. Solo Marea conserva su superficie transparente.
    readonly property bool islands: ShellLayout.shellIslands
        && !bar.marea
    // Módulos (categoría Módulos): interruptores de la barra. En Marea
    // se respeta igual; las islas siguen a sus grupos.
    readonly property bool modMenu: (Modules.revision, Modules.enabled("bar", "menu"))
    readonly property bool modWorkspaces: (Modules.revision, Modules.enabled("bar", "workspaces"))
    readonly property bool modActive: (Modules.revision, Modules.enabled("bar", "active"))
    readonly property bool modClock: (Modules.revision, Modules.enabled("bar", "clock"))
    readonly property bool modResources: (Modules.revision, Modules.enabled("bar", "resources"))
    readonly property bool modTray: (Modules.revision, Modules.enabled("bar", "tray"))
    readonly property bool modStatus: (Modules.revision, Modules.enabled("bar", "status"))
    readonly property bool modSession: (Modules.revision, Modules.enabled("bar", "session"))
    // Aire respecto al filo cuando la pieza flota; 0 si está pegada. Sólo
    // Cápsula y Retro pueden despegarse del filo (Caparazón siempre nace
    // pegada). Marea conserva su barra transparente a todo lo ancho.
    readonly property int capsuleGap: ShellLayout.shellCapsule && !bar.marea
        && !ShellLayout.barAttachedToEdge ? ShellLayout.barFloatingGap : 0

    // Aire de los extremos en la barra horizontal: el labio del trazo deja
    // la pared visible radiusTop px dentro del frame y el aire de la sombra
    // suma shadowPad; sin descontarlos el lanzador y el botón de apagado
    // quedaban a 2 px del filo.
    // En Cápsula no hay labio cóncavo: las esquinas son convexas y los
    // módulos, centrados en alto, no las rozan. Arrastrar ahí la
    // compensación del labio dejaba el contenido demasiado adentro, así
    // que el inset solo vive en los estilos Caparazón.
    readonly property int edgeInset: bar.capsule ? 0 : Theme.radiusTop
    readonly property int edgeMargin: Theme.shadowPad
        + bar.edgeInset + Theme.padH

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
        || bar.barDockPopupOpen
    readonly property string smartState:
        BarSmartHide.stateFor(bar.anchored, bar.pointerOnBar)
    readonly property bool wantsReveal:
        bar.shown && !GameMode.fullscreen
            && (bar.anchored || bar.smartState === "revealed")
            && !ShellLayout.mareaSwitching
            && !ShellLayout.barSwitching

    readonly property bool atBottom: bar.position === "bottom"
    readonly property bool atLeft: bar.position === "left"
    readonly property bool atRight: bar.position === "right"
    readonly property bool vertical: bar.atLeft || bar.atRight
    // Cada orientación vive en su propio Loader: solo se instancia el grupo
    // que se ve. La bandeja activa se expone a través del item cargado.
    readonly property var activeTray: bar.vertical
        ? (verticalContent.item
            ? verticalContent.item.trayV
            : (barDockVertical.item ? barDockVertical.item.tray : trayFallback))
        : (horizontalContent.item
            ? horizontalContent.item.tray
            : (barDockHorizontal.item ? barDockHorizontal.item.tray : trayFallback))

    anchors {
        top: bar.vertical ? true : !bar.atBottom
        bottom: bar.vertical ? true : bar.atBottom
        left: bar.vertical ? bar.atLeft : true
        right: bar.vertical ? bar.atRight : true
    }
    // La ventana es más ancha que la barra por shadowPad: ese aire alberga
    // la sombra. Los márgenes laterales se descuentan para que la barra
    // visible siga midiendo exactamente barWidthFrac del monitor.
    margins {
        top: 0
        bottom: 0
        left: bar.vertical
            ? (bar.atLeft ? 0 : bar.sideMargin - Theme.shadowPad)
            : (bar.marea ? 0 : bar.sideMargin - Theme.shadowPad)
        right: bar.vertical
            ? (bar.atRight ? 0 : bar.sideMargin - Theme.shadowPad)
            : (bar.marea ? 0 : bar.sideMargin - Theme.shadowPad)
    }

    // Acabado SÓLIDO tipo Material 3 (sin blur ni borde): superficie opaca.
    // El alto incluye el aire inferior de la sombra; exclusiveZone reserva
    // sólo la franja de la barra para el resto de ventanas.
    visible: bar.shown && !GameMode.fullscreen
    // Horizontal: 40 px de alto más el aire de la sombra. Vertical: 40 px de
    // ancho (mismo grosor) y todo el alto del monitor.
    implicitWidth: bar.vertical
        ? Theme.barHeight + Theme.shadowPad + bar.capsuleGap
        : (screen ? screen.width : 0)
    // En Modo Marea la ventana crece hasta el alto máximo del visualizador
    // (1.5 veces la barra) para que la onda quepa; la franja reservada a las
    // ventanas sigue siendo sólo la barra (exclusiveZone).
    implicitHeight: bar.vertical
        ? (screen ? screen.height : 0)
        : (bar.marea ? Math.round(Theme.barHeight * 1.5)
            : bar.thickness + Theme.shadowPad + bar.capsuleGap)
    // Dinámica y oculta no reserva franja: las ventanas llegan al borde.
    // Con la cápsula flotante anclada se reserva también su aire.
    exclusiveZone: bar.shown && !GameMode.fullscreen
        ? BarSmartHide.exclusiveZone(bar.anchored, bar.thickness)
            + (bar.anchored ? bar.capsuleGap : 0)
        : 0
    color: "transparent"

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
                ? Theme.barHeight + Theme.shadowPad + bar.capsuleGap
                : (bar.screen ? bar.screen.width : bar.width),
            surfaceHeight: bar.vertical
                ? (bar.screen ? bar.screen.height : bar.height)
                : bar.thickness + Theme.shadowPad + bar.capsuleGap,
            barThickness: bar.thickness,
            shadowPad: Theme.shadowPad,
            hotEdge: Theme.barHotEdge,
            floatGap: bar.capsuleGap
        })
        x: rect.x
        y: rect.y
        width: rect.width
        height: rect.height
    }

    // El puntero al filo devuelve la barra y la mantiene mientras esté
    // encima o haya un menú abierto, como el dock.
    HoverHandler {
        onHoveredChanged: {
            if (hovered) {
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

    onMenuOpenChanged: if (!menuOpen && pointerLeft)
        hideGrace.restart()

    // Efecto de entrada: "nace del borde". La barra se destapa desde el filo
    // de la pantalla hacia dentro (crece desde el borde) con un leve fundido.
    // En modo dinámico `reveal` vuelve a 0 cuando el puntero no está
    // encima: la barra se retira hacia el filo (el frame encoge y recorta).
    property real reveal: 0
    Component.onCompleted: reveal = bar.wantsReveal ? 1 : 0
    onWantsRevealChanged: reveal = bar.wantsReveal ? 1 : 0
    Behavior on reveal {
        NumberAnimation {
            duration: bar.wantsReveal ? 460 : 220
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
                effect: ShellLayout.mareaEffect
            }
        }
    }

    Item {
        id: frame
        // Horizontal: ocupa el ancho y crece en alto desde el filo. Vertical:
        // ocupa todo el alto y crece en ancho desde el filo lateral.
        x: bar.vertical
            ? (bar.atLeft ? bar.capsuleGap : parent.width - bar.capsuleGap - width)
            : 0
        y: bar.vertical
            ? 0
            : (bar.atBottom
                ? parent.height - bar.capsuleGap - height
                : bar.capsuleGap)
        width: bar.vertical
            ? bar.reveal * (Theme.barHeight + Theme.shadowPad)
            : parent.width
        height: bar.vertical
            ? parent.height
            : bar.reveal * (bar.thickness + Theme.shadowPad)
        clip: true
        opacity: 0.25 + 0.75 * bar.reveal
        // Centro de la barra visible. El frame incluye el aire de la sombra,
        // así que centrar los módulos en él los deja pegados al borde
        // interior en vez de en el centro de la barra.
        readonly property real barCenterX: bar.vertical
            ? (bar.atLeft
                ? Theme.barHeight / 2
                : parent.width - Theme.barHeight / 2)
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
                ? Theme.shadowPad + bar.thickness / 2
                : bar.thickness / 2)
        Item {
            id: barCenterV
            y: frame.barCenterY
            width: 0
            height: 0
        }

        // Silueta de la barra: se declara una vez y la usan la sombra y la
        // superficie, así que las dos dibujan exactamente la misma forma.
        component GlassPath: ShapePath {
            readonly property int rt: Theme.radiusTop
            readonly property int rb: Theme.radius
            readonly property int rc: Theme.capsuleRadius
            readonly property bool capsule: ShellLayout.shellCapsule
            // Largo a lo largo del filo y grosor hacia dentro. Los da la
            // instancia: dentro del componente `parent` no resuelve al Shape.
            required property real len
            required property real thick

            // El trazado se dibuja siempre con el filo arriba (y = 0): los
            // estilos Caparazón llevan el labio cóncavo y las Cápsula son un
            // rectángulo redondeado común. Llevarlo a cada borde es mapear
            // los puntos: abajo e izquierda son espejos (invierten el sentido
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

            startX: px(capsule ? rc : 0, 0)
            startY: py(capsule ? rc : 0, 0)

            // borde pegado al filo de la pantalla
            PathLine {
                x: px(capsule ? len - rc : len, 0)
                y: py(capsule ? len - rc : len, 0)
            }

            // primera esquina del filo: en Caparazón se vacía hacia dentro;
            // en Cápsula es una esquina redondeada convexa.
            PathArc {
                x: px(capsule ? len : len - rt, capsule ? rc : rt)
                y: py(capsule ? len : len - rt, capsule ? rc : rt)
                radiusX: capsule ? rc : rt
                radiusY: capsule ? rc : rt
                direction: inverse(capsule
                    ? PathArc.Clockwise : PathArc.Counterclockwise)
                useLargeArc: false
            }

            // lado opuesto al filo (derecho)
            PathLine {
                x: px(capsule ? len : len - rt,
                    capsule ? thick - rc : thick - rb)
                y: py(capsule ? len : len - rt,
                    capsule ? thick - rc : thick - rb)
            }

            // esquina opuesta al filo: convexa
            PathArc {
                x: px(capsule ? len - rc : len - rt - rb, thick)
                y: py(capsule ? len - rc : len - rt - rb, thick)
                radiusX: capsule ? rc : rb
                radiusY: capsule ? rc : rb
                direction: inverse(PathArc.Clockwise)
                useLargeArc: false
            }

            // borde opuesto a la pantalla
            PathLine {
                x: px(capsule ? rc : rt + rb, thick)
                y: py(capsule ? rc : rt + rb, thick)
            }

            // segunda esquina convexa
            PathArc {
                x: px(capsule ? 0 : rt,
                    capsule ? thick - rc : thick - rb)
                y: py(capsule ? 0 : rt,
                    capsule ? thick - rc : thick - rb)
                radiusX: capsule ? rc : rb
                radiusY: capsule ? rc : rb
                direction: inverse(PathArc.Clockwise)
                useLargeArc: false
            }

            // lado opuesto al filo (izquierdo)
            PathLine {
                x: px(capsule ? 0 : rt, capsule ? rc : rt)
                y: py(capsule ? 0 : rt, capsule ? rc : rt)
            }

            // segunda esquina del filo: en Caparazón se vacía hacia dentro;
            // en Cápsula cierra el rectángulo redondeado.
            PathArc {
                x: px(capsule ? rc : 0, 0)
                y: py(capsule ? rc : 0, 0)
                radiusX: capsule ? rc : rt
                radiusY: capsule ? rc : rt
                direction: inverse(capsule
                    ? PathArc.Clockwise : PathArc.Counterclockwise)
                useLargeArc: false
            }
        }

        // Sombra de elevación: la misma configuración que usa el dock
        // (blurMax 32 y el desenfoque activo). Con el desenfoque apagado el
        // efecto dejaba su búfer de textura sin inicializar y al
        // reposicionar la barra aparecían bandas de color al final.
        //
        // Un MultiEffect que referencia la silueta comparte su textura y la
        // encoge (shadowScale): en Liquid Glass no hay sombra (dejaba un
        // halo oscuro alrededor) y el Loader ni siquiera instancia el efecto.
        Loader {
            id: elevation
            active: !Theme.liquidGlass && !Theme.comic && !GameMode.active && !bar.islands
            x: glass.x
            y: glass.y
            width: glass.width
            height: glass.height
            // En Modo Marea no hay superficie ni sombra: el fondo se funde.
            opacity: bar.marea ? 0 : 1

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.dur
                    easing.type: Easing.OutCubic
                }
            }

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
                    // La sombra cae hacia dentro de la pantalla: hacia abajo
                    // cuando la barra está arriba, hacia arriba cuando está
                    // abajo y hacia el interior cuando está en un lateral.
                    shadowHorizontalOffset: bar.atLeft
                        ? Theme.shadowOffsetY
                        : (bar.atRight ? -Theme.shadowOffsetY : 0)
                    shadowVerticalOffset: bar.vertical
                        ? 0
                        : (bar.atBottom ? -Theme.shadowOffsetY : Theme.shadowOffsetY)
                }
            }
        }


        // Sombra dura de Cómic: el MultiEffect de elevación comparte la
        // textura de la silueta y encogía el shader a una raya al centro,
        // así que en Cómic la sombra es la misma silueta Caparazón en
        // negro, desplazada hacia dentro de la pantalla.
        Shape {
            visible: Theme.comic && !bar.marea && !GameMode.active && !bar.islands
            x: glass.x + (bar.atLeft ? 3 : (bar.atRight ? -3 : 0))
            y: glass.y + (bar.vertical ? 0
                : (bar.atBottom ? -3 : 3))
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

            GlassPath {
                len: glass.pathLen
                thick: glass.pathThick
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: "black"
            }
        }

        Shape {
            id: glass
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
                ? (bar.atLeft ? 0 : parent.width - width)
                : (bar.marea ? 0 : Theme.shadowPad)
            y: bar.vertical ? 0 : (bar.atBottom ? parent.height - height : 0)
            width: bar.vertical
                ? Theme.barHeight
                : (bar.marea ? parent.width : parent.width - 2 * Theme.shadowPad)
            height: bar.vertical ? parent.height : bar.thickness
            // El fondo de la barra desaparece en Modo Marea con fundido;
            // en Islas lo sustituyen las capsulitas por grupos.
            opacity: bar.marea || bar.islands ? 0 : 1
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

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.dur
                    easing.type: Easing.OutCubic
                }
            }

            // El estilo "borde" añade el filo de énfasis a la silueta actual
            // sin tocar radios ni trayectoria; "liso" la deja sin borde.
            GlassPath {
                len: glass.pathLen
                thick: glass.pathThick
                strokeWidth: ShellLayout.shellAccentBorder
                    ? Theme.shellOutlineWidth : 0
                strokeColor: ShellLayout.shellAccentBorder
                    ? Theme.shellOutlineColor : "transparent"
                // Superficie Material 3 sólida (token surfaceContainer).
                fillColor: Theme.surface
            }
        }

        Loader {
            id: horizontalContent
            anchors.fill: parent
            active: !bar.vertical && !bar.barDock
            sourceComponent: Component {
                Item {
                    anchors.fill: parent
                    property alias tray: tray
                    // Límites de cada isla: menú, escritorios, ventana
                    // activa, reloj, recursos+bandeja, sistema y sesión.
                    readonly property real islandPad: parent.width < 1100 ? 7 : 11
                    readonly property real trayX: rightCluster.x + tray.x
                    // Sin recursos (apagados en Módulos o fundidos en
                    // barra compacta) la isla arranca en la bandeja:
                    // antes solo miraba la opacidad, que sigue en 1
                    // con el módulo apagado, y quedaba el hueco
                    // fantasma de los anillos.
                    readonly property bool resourcesShown:
                        bar.modResources && resourceMonitor.opacity > 0
                    readonly property real resourcesX:
                        resourcesShown ? resourceMonitor.x : trayX
                    readonly property real resourcesRight:
                        bar.modTray ? trayX + tray.width
                            : resourceMonitor.x + resourceMonitor.width
                    readonly property var islandXs: [
                        launcher.x - islandPad,
                        workspaces.x - islandPad,
                        activeWindow.x - islandPad,
                        centerCluster.x - islandPad,
                        resourcesX - islandPad,
                        rightCluster.x + statusCluster.x - islandPad,
                        rightCluster.x + statusCluster.x + powerButton.x
                            - islandPad
                    ]
                    readonly property var islandWs: [
                        launcher.width + islandPad * 2,
                        workspaces.width + islandPad * 2,
                        activeWindow.width + islandPad * 2,
                        centerCluster.width + islandPad * 2,
                        resourcesRight - resourcesX + islandPad * 2,
                        powerButton.x - 28 + islandPad * 2,
                        powerButton.width + islandPad * 2
                    ]
                    readonly property var islandShown: [
                        bar.modMenu, bar.modWorkspaces,
                        activeWindow.visible, bar.modClock,
                        bar.modResources || bar.modTray, bar.modStatus,
                        bar.modSession
                    ]
                    // Centro visible de la franja: los grupos se anclan a un
                    // hermano dentro de este componente (los anchors no
                    // cruzan a los hermanos del Loader).
                    Item {
                        id: barCenterV
                        y: bar.atBottom
                            ? Theme.shadowPad + Theme.barHeight / 2
                            : Theme.barHeight / 2
                        width: 0
                        height: 0
                    }
                    // Islas: capsulitas detrás de cada grupo, en el mismo
                    // sistema de coordenadas que el contenido para que
                    // abracen exactamente a sus elementos.
                    Repeater {
                        model: bar.islands ? 7 : 0
                        GlassCard {
                            required property int index
                            visible: islandShown[index]
                            radius: Theme.capsuleRadius
                            comicStrong: true
                            fill: Theme.comic
                                ? Qt.darker(Theme.m3Primary, 1.9)
                                : Theme.surface
                            x: islandXs[index]
                            y: barCenterV.y - bar.thickness / 2
                            width: islandWs[index]
                            height: bar.thickness
                            // La isla de recursos+bandeja no lleva Behavior:
                            // su geometría ya sigue el ancho animado de la
                            // bandeja (260 ms); un Behavior propio se
                            // reiniciaba cada cuadro, perseguía al
                            // contenido con retraso y al plegar/desplegar
                            // la isla salía empujada de lado.
                            Behavior on x {
                                enabled: index !== 4
                                NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
                            }
                            Behavior on width {
                                enabled: index !== 4
                                NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                        // ── Izquierda: escritorios + ventana activa ────────────────
                        // Módulos independientes: el selector queda anclado a la
                        // izquierda y la ventana activa crece hacia la derecha sin
                        // desplazarlo.
                        LauncherButton {
                            id: launcher
                            visible: !bar.vertical && bar.modMenu
                            width: bar.modMenu ? implicitWidth : 0
                            anchors {
                            left: parent.left; leftMargin: bar.edgeMargin
                            verticalCenter: barCenterV.verticalCenter
                        }
                            onActivated: bar.openAppMenu()
                        }

                        Workspaces {
                            id: workspaces
                            visible: !bar.vertical && bar.modWorkspaces
                            width: bar.modWorkspaces ? implicitWidth : 0
                            vertical: bar.vertical
                            screenName: bar.screen ? bar.screen.name : ""
                            service: bar.workspacesService
                            anchors {
                                left: launcher.right
                                leftMargin: bar.islands ? 32 : 14
                                verticalCenter: barCenterV.verticalCenter
                            }
                        }

                        ActiveWindow {
                            id: activeWindow
                            visible: !bar.vertical && bar.modActive && appId !== ""
                            vertical: bar.vertical
                            anchors {
                                left: workspaces.right; leftMargin: bar.islands ? 32 : 20
                                verticalCenter: barCenterV.verticalCenter
                            }
                            appId: bar.activeWindowAppId
                            compact: bar.compactBar
                        }

                        // ── Centro: actualización + reloj + notificación activa ──
                        // El grupo completo se centra. Al entrar una actualización o
                        // una notificación, el reloj corre y el chip aparece a su lado.
                        Row {
                            id: centerCluster
                            visible: !bar.vertical && bar.modClock
                            anchors {
                                horizontalCenter: parent.horizontalCenter
                                verticalCenter: barCenterV.verticalCenter
                            }
                            spacing: 8

                            UpdateChip {
                                onActivated: bar.openSecondMenu("configs")
                            }
                            Clock {
                                compact: bar.compactBar
                                tipAbove: bar.atBottom
                                barAtLeft: bar.atLeft
                                onActivated: bar.openSecondMenu()
                            }
                            NotificationChip {
                                server: bar.notificationServer
                                suppressed: bar.quickState
                                    ? bar.quickState.doNotDisturb : false
                            }
                            MediaChip {}
                        }

                        // ── Derecha: recursos + bandeja + red + volumen ───────────
                        // El monitor se ancla por separado para que al cambiar su
                        // contenido no mueva la bandeja.
                        // En pantallas angostas (barra compacta) los anillos no caben
                        // junto al reloj, así que aparecen sólo cuando la bandeja está
                        // plegada: ocupan el hueco que ésta deja libre. Se ven los que
                        // estén activos en el panel del monitor del sistema.
                        ResourceMonitor {
                            id: resourceMonitor

                            readonly property bool ringsShown:
                                !bar.compactBar || tray.collapsed

                            visible: !bar.vertical && bar.modResources && opacity > 0
                            opacity: ringsShown ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.durFast + 60
                                    easing.type: Easing.OutCubic
                                }
                            }

                            transform: Translate {
                                x: resourceMonitor.ringsShown ? 0 : 10

                                Behavior on x {
                                    NumberAnimation {
                                        duration: Theme.durFast + 60
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            anchors {
                                right: rightCluster.left; rightMargin: 16
                                verticalCenter: barCenterV.verticalCenter
                            }
                            cpu: bar.cpuUsage
                            ram: bar.ramUsage
                            gpu: bar.gpuUsage
                            swap: bar.swapUsage
                            network: bar.networkUsage
                            temperature: bar.resources ? bar.resources.temperature : 0
                            resources: bar.resources
                            tipAbove: bar.atBottom
                            onActivated: bar.openSecondMenu("sistema")
                        }

                        Row {
                            id: rightCluster
                            visible: !bar.vertical
                            anchors {
                                right: parent.right; rightMargin: bar.edgeMargin
                                verticalCenter: barCenterV.verticalCenter
                            }
                            // Misma separación monitor ↔ bandeja ↔ grupo de red.
                            spacing: bar.islands ? 32 : 16

                            Tray {
                                id: tray
                                visible: bar.modTray
                                trayMenuState: bar.trayMenuState
                                menusAbove: bar.atBottom
                            }

                            // Iconos de estado juntos, con su ritmo interno corto.
                            Row {
                                id: statusCluster
                                spacing: 4

                                Network { visible: bar.modStatus }
                                PowerProfile {
                                    visible: bar.modStatus
                                    onActivated: bar.openSecondMenu("energia")
                                }
                                BluetoothIndicator { visible: bar.modStatus }
                                BatteryRing {
                                    shown: bar.modStatus
                                    onActivated: bar.openSecondMenu("energia")
                                }
                                MicVolume {
                                    visible: bar.modStatus
                                    onActivated: bar.openSecondMenu("audio")
                                }
                                Volume {
                                    visible: bar.modStatus
                                    onActivated: bar.openSecondMenu("audio")
                                }
                                QuickSettingsButton {
                                    visible: bar.modStatus
                                    onActivated: bar.openSecondMenu("rapidas")
                                }
                                // Aire extra en Islas: la sesión va en
                                // su propia capsulita.
                                Item {
                                    visible: bar.islands
                                    width: 24
                                    height: 1
                                }
                                PowerButton {
                                    id: powerButton
                                    visible: bar.modSession
                                    onActivated: bar.openPowerMenu()
                                }
                            }
                        }
                }
            }
        }

        Loader {
            id: verticalContent
            anchors.fill: parent
            active: bar.vertical && !bar.barDock
            sourceComponent: Component {
                Item {
                    anchors.fill: parent
                    property alias trayV: trayV
                    readonly property real islandPad: 6
                    // Un solo progreso (trayV.open) manda en la isla:
                    // su borde superior interpola entre la cima de los
                    // anillos (plegada) y la cima de la bandeja
                    // desplegada, con el borde inferior fijo. Los
                    // anillos ya no van anclados a la bandeja: se
                    // quedan en su sitio desvaneciéndose mientras la
                    // bandeja crece sobre su espacio. Antes la bandeja
                    // los empujaba hacia el reloj y la isla los
                    // seguía: se hacía grandota en ambos sentidos.
                    readonly property real trayBottomV:
                        trayV.y + trayV.height
                    readonly property real resourcesTopCollapsed:
                        trayBottomV - 42 - resourceMonitorV.height
                    readonly property real resourcesTopExpanded:
                        trayBottomV - trayV.expandedHeight
                    // La interpolación sola no basta: si la cima de
                    // los anillos queda por encima de la bandeja
                    // desplegada, el borde baja mientras la bandeja
                    // sube y por unos cuadros el contenido le gana a
                    // la isla. El borde nunca pasa del alto real
                    // animado de la bandeja (con 2 px de seguridad),
                    // así la isla siempre va por delante.
                    readonly property real resourcesY: Math.min(
                        resourcesTopCollapsed
                        + (resourcesTopExpanded - resourcesTopCollapsed)
                            * trayV.open,
                        trayV.y - 2)
                    // Sin recursos la isla arranca en la bandeja, sin
                    // el hueco fantasma de los anillos; sin bandeja,
                    // abraza solo los anillos.
                    readonly property real resourcesIslandTop:
                        !bar.modResources ? trayV.y
                            : !bar.modTray ? resourceMonitorV.y
                            : resourcesY
                    readonly property real resourcesIslandBottom:
                        bar.modTray ? trayBottomV
                            : resourceMonitorV.y + resourceMonitorV.height
                    readonly property var islandYs: [
                        verticalTop.y + launcherV.y - islandPad,
                        verticalTop.y + workspacesV.y - islandPad,
                        verticalTop.y + activeWindowV.y - islandPad,
                        verticalCenterGroup.y - islandPad,
                        resourcesIslandTop - islandPad,
                        verticalStatusIcons.y - islandPad,
                        verticalStatusIcons.y + powerButtonV.y - islandPad
                    ]
                    readonly property var islandHs: [
                        launcherV.height + islandPad * 2,
                        workspacesV.height + islandPad * 2,
                        activeWindowV.height + islandPad * 2,
                        verticalCenterGroup.height + islandPad * 2,
                        resourcesIslandBottom - resourcesIslandTop
                            + islandPad * 2,
                        powerButtonV.y - 26 + islandPad * 2,
                        powerButtonV.height + islandPad * 2
                    ]
                    readonly property var islandShown: [
                        bar.modMenu, bar.modWorkspaces,
                        activeWindowV.visible, bar.modClock,
                        bar.modResources || bar.modTray, bar.modStatus,
                        bar.modSession
                    ]
                    Item {
                        id: barCenter
                        x: frame.barCenterX
                        width: 0
                        height: 0
                    }
                    Repeater {
                        model: bar.islands ? 7 : 0
                        GlassCard {
                            required property int index
                            visible: islandShown[index]
                            radius: Theme.capsuleRadius
                            comicStrong: true
                            fill: Theme.comic
                                ? Qt.darker(Theme.m3Primary, 1.9)
                                : Theme.surface
                            x: barCenter.x - Theme.barHeight / 2
                            y: islandYs[index]
                            width: Theme.barHeight
                            height: islandHs[index]
                            // Igual que en horizontal: la isla de la
                            // bandeja sigue su alto animado sin Behavior
                            // propio, para no perseguirla con retraso.
                            Behavior on y {
                                enabled: index !== 4
                                NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
                            }
                            Behavior on height {
                                enabled: index !== 4
                                NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
                            }
                        }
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
                                top: parent.top; topMargin: Theme.padH + bar.edgeInset
                                horizontalCenter: barCenter.horizontalCenter
                            }
                            spacing: bar.islands ? 26 : 14

                            LauncherButton {
                                id: launcherV
                                visible: bar.modMenu
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                onActivated: bar.openAppMenu()
                            }

                            Workspaces {
                                id: workspacesV
                                visible: bar.modWorkspaces
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                vertical: true
                                screenName: bar.screen ? bar.screen.name : ""
                                service: bar.workspacesService
                            }

                            ActiveWindow {
                                id: activeWindowV
                                visible: bar.modActive && appId !== ""
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                vertical: true
                                appId: bar.activeWindowAppId
                                compact: bar.compactBar
                            }
                        }

                        ColumnLayout {
                            id: verticalCenterGroup
                            visible: bar.vertical && bar.modClock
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
                                onActivated: bar.openSecondMenu("configs")
                            }
                            Clock {
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                vertical: true
                                tipAbove: false
                                barAtLeft: bar.atLeft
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
                                bottom: parent.bottom; bottomMargin: Theme.padH + bar.edgeInset
                                horizontalCenter: barCenter.horizontalCenter
                            }
                            spacing: 4

                            Network {
                                visible: bar.modStatus
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                            }
                            PowerProfile {
                                visible: bar.modStatus
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                onActivated: bar.openSecondMenu("energia")
                            }
                            BluetoothIndicator {
                                visible: bar.modStatus
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                            }
                            BatteryRing {
                                shown: bar.modStatus
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                onActivated: bar.openSecondMenu("energia")
                            }
                            MicVolume {
                                visible: bar.modStatus
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                onActivated: bar.openSecondMenu("audio")
                            }
                            Volume {
                                visible: bar.modStatus
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                onActivated: bar.openSecondMenu("audio")
                            }
                            QuickSettingsButton {
                                visible: bar.modStatus
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                onActivated: bar.openSecondMenu("rapidas")
                            }
                            // Aire extra en Islas: la sesión va en su
                            // propia capsulita.
                            Item {
                                visible: bar.islands
                                Layout.preferredHeight: 18
                                Layout.preferredWidth: 1
                            }
                            PowerButton {
                                id: powerButtonV
                                visible: bar.modSession
                                Layout.fillWidth: false
                                Layout.alignment: Qt.AlignHCenter
                                onActivated: bar.openPowerMenu()
                            }
                        }

                        Tray {
                            id: trayV
                            z: 1
                            visible: bar.modTray
                            shown: bar.vertical && bar.modTray
                            vertical: true
                            barAtLeft: bar.atLeft
                            trayMenuState: bar.trayMenuState
                            menusAbove: true
                            anchors {
                                bottom: verticalStatusIcons.top; bottomMargin: 16
                                horizontalCenter: barCenter.horizontalCenter
                            }
                        }

                        ResourceMonitor {
                            id: resourceMonitorV
                            visible: bar.vertical && bar.modResources && opacity > 0
                            vertical: true
                            barAtLeft: bar.atLeft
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
                            readonly property bool ringsShown: trayV.collapsed
                            // Sin Behavior propio: la opacidad sigue el
                            // mismo reloj que el pliegue de la bandeja
                            // (260 ms OutCubic). Con su propio fundido de
                            // 190 ms los anillos y la isla terminaban
                            // antes que la bandeja y se veía ghosting.
                            opacity: 1 - trayV.open
                            onActivated: bar.openSecondMenu("sistema")
                            // Fijos en su sitio: 16 (aire) + 26 (bandeja
                            // plegada) + 16 (aire) sobre los iconos de
                            // estado. Si se anclaran a la bandeja, ésta
                            // los empujaría hacia arriba al crecer.
                            anchors {
                                bottom: verticalStatusIcons.top
                                bottomMargin: 58
                                horizontalCenter: barCenter.horizontalCenter
                            }
                        }
                }
            }
        }

        Loader {
            id: barDockHorizontal
            anchors.fill: parent
            active: !bar.vertical && bar.barDock
            sourceComponent: Component {
                BarDockHorizontal {
                    host: bar
                    apps: barDockApps
                }
            }
        }

        Loader {
            id: barDockVertical
            anchors.fill: parent
            active: bar.vertical && bar.barDock
            sourceComponent: Component {
                BarDockVertical {
                    host: bar
                    apps: barDockApps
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
            && !bar.barDock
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
            && !bar.barDock
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: bar.closeTrayMenu()
    }

    // Capa modal a pantalla completa para cerrar el menú al pulsar el
    // escritorio o cualquier ventana. Queda por debajo del popup del menú
    // (que sigue recibiendo sus propios clics) y deja un hueco sobre la
    // fila de iconos para no romper el cambio de bandeja en un solo clic.
    Loader {
        active: bar.activeTrayMenu !== null
        sourceComponent: PanelWindow {
            id: menuClickCatcher
            screen: bar.screen
            visible: true
            anchors { top: true; left: true; right: true; bottom: true }
            exclusiveZone: 0
            focusable: false
            color: "transparent"

            mask: Region {
                x: 0
                y: 0
                width: bar.screen ? bar.screen.width : bar.width
                height: bar.screen ? bar.screen.height : bar.height

                Region {
                    x: bar.barDock
                        ? (bar.atRight
                            ? (bar.screen ? bar.screen.width : bar.width) - Theme.barHeight
                            : 0)
                        : hitArea.x + bar.activeTray.mapToItem(hitArea, 0, 0).x
                    y: bar.barDock
                        ? (bar.atBottom
                            ? (bar.screen ? bar.screen.height : bar.height) - Theme.barHeight
                            : 0)
                        : (bar.vertical
                            ? hitArea.y + bar.activeTray.mapToItem(hitArea, 0, 0).y
                            : (bar.atBottom
                                ? (bar.screen ? bar.screen.height : bar.height) - Theme.barHeight
                                : 0))
                    width: bar.barDock
                        ? (bar.vertical ? Theme.barHeight
                            : (bar.screen ? bar.screen.width : bar.width))
                        : bar.activeTray.width
                    height: bar.barDock
                        ? (bar.vertical
                            ? (bar.screen ? bar.screen.height : bar.height)
                            : Theme.barHeight)
                        : (bar.vertical ? bar.activeTray.height : Theme.barHeight)
                    intersection: Intersection.Subtract
                }
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onPressed: bar.closeTrayMenu()
            }
        }
    }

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
    Item { id: trayFallback; visible: false; width: 0; height: 0 }
}

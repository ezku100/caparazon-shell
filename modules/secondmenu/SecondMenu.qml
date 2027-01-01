import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"
import "../appmenu"
import "../music"

// Menú secundario (calendario). Comparte el chrome del menú de apps pero es
// independiente: no tiene buscador y sólo expone la categoría Calendario.
PanelWindow {
    id: root

    required property var menuState
    // Pantalla que instancia este menú (la de su barra). Se pasa como
    // valor plano: la propiedad `screen` de la ventana se re-resuelve al
    // mapearse y, si `visible` depende de ella, Qt avisa de un ciclo.
    required property var menuScreen
    required property var screen
    property var notificationHistory: null
    // Estado global de la shell (no molestar, mantener despierto).
    property var quickState: null

    // El tile de sesión pide el menú de energía: lo propaga a la barra.
    signal powerRequested()

    // Métricas del monitor del sistema: llegan desde la barra.
    property int cpuUsage: 0
    property int ramUsage: 0
    property int gpuUsage: 0
    property int swapUsage: 0
    property int networkUsage: 0
    property int temperature: 0
    property string cpuModel: ""
    property var metricSamples: []
    property var resources: null

    // Preferencia compartida entre la categoría Música, sus Configs y el
    // visualizador de fondo. La instancia vive en shell.qml para que siga
    // viva con el menú cerrado.
    property var musicSettings: null

    readonly property bool opened: menuState ? menuState.opened : false
    // El Loader de la barra monta esta ventana al abrir. Sin `armed` nacería
    // ya con `active` en true y los Behavior de entrada no tendrían ninguna
    // transición que animar; se enciende un turno después del montaje.
    property bool armed: false
    readonly property bool active: armed && opened
        && menuState.activeScreen === screen
    property bool closing: false

    Component.onCompleted: Qt.callLater(function() {
        root.armed = true;
        // Si la ventana se monta ya abierta, onOpenedChanged no dispara:
        // se aplica aquí el ajuste inicial que haría esa señal.
        root.markVisited(root.displayedCategory);
        if (root.opened && root.category === "calendario"
                && calendarLoader.item
                && typeof calendarLoader.item.resetToToday === "function")
            calendarLoader.item.resetToToday();
    })
    property bool overlayOpen: false

    readonly property int animDuration: 220
    // Lenguaje unificado de apertura/cierre (ver tests/test_menus_animacion.py).
    readonly property int animOpen: 260
    readonly property int animClose: 170
    readonly property int cardWidth: Math.min(800,
        Math.max(620, Math.round((screen ? screen.width : 1920) * 0.55)))
    readonly property int cardHeight: Math.min(550,
        Math.max(430, Math.round((screen ? screen.height : 1080) * 0.70)))
    readonly property int railWidth: 60
    readonly property int railInset: 8
    readonly property string category: menuState ? menuState.category : "calendario"

    // Categoría realmente en pantalla: al cambiar, el panel saliente se
    // desvanece y se desplaza antes de montar el entrante, que entra
    // desde el lado hacia el que se avanzó en el rail.
    property string displayedCategory: "calendario"
    property int categoryDirection: 1
    // Categorías ya visitadas en esta apertura. Cada panel se crea la
    // primera vez que se selecciona y queda vivo (oculto) mientras el
    // submenú siga abierto: antes un solo Loader destruía y recreaba el
    // panel completo en cada cambio, y eso era la lentitud al moverse.
    property var visitedCategories: ({})

    function markVisited(key) {
        if (root.visitedCategories[key])
            return;
        const next = Object.assign({}, root.visitedCategories);
        next[key] = true;
        root.visitedCategories = next;
    }

    function categoryIndex(key) {
        for (let i = 0; i < root.categories.length; ++i) {
            if (root.categories[i].key === key)
                return i;
        }
        return 0;
    }

    onCategoryChanged: {
        if (!root.opened) {
            root.displayedCategory = root.category;
            return;
        }
        if (root.category === root.displayedCategory)
            return;
        root.categoryDirection =
            root.categoryIndex(root.category)
                >= root.categoryIndex(root.displayedCategory) ? 1 : -1;
        // El panel entrante empieza a crearse ya, en paralelo al fundido.
        root.markVisited(root.category);
        categoryTransition.restart();
    }

    readonly property var baseCategories: [
        { key: "rapidas", icon: "preferences-system", label: "Configs rápidas" },
        { key: "calendario", icon: "notifications", label: "Calendario" },
        { key: "musica", icon: "audio", label: "Música" },
        { key: "audio", icon: "audio-volume-high", label: "Audio" },
        { key: "energia", icon: "battery", label: "Energía y batería" },
        { key: "diseno", icon: "applications-graphics", label: "Diseño" },
        { key: "sistema", icon: "utilities-system-monitor", label: "Monitor del sistema" },
        { key: "configs", glyph: "猫", label: "Configs de Caparazón Shell" },
        { key: "modulos", icon: "view-grid", label: "Módulos" }
    ]

    // Los ajustes de niri sólo existen en niri: en Plasma los controla KDE
    // desde las preferencias del sistema.
    readonly property var niriConfigsCategory: ({
        key: "niri-configs",
        icon: "preferences-desktop-theme",
        label: "Niri configs"
    })

    readonly property var categories: CompositorService.niri
        ? baseCategories.concat([root.niriConfigsCategory])
        : baseCategories

    function close() {
        if (root.menuState)
            root.menuState.close();
    }

    // URL -> ruta real: el Process lanza bash con esta ruta.
    readonly property string openAppScript: decodeURIComponent(
        String(Qt.resolvedUrl("openapp.sh")).replace(/^file:\/\//, ""))

    function openNotificationApp(entry) {
        if (!entry || entry.length === 0)
            return;
        openAppProc.command = ["bash", root.openAppScript, entry];
        openAppProc.running = true;
        root.close();
    }

    // La ventana vive solo mientras el menu esta abierto o cerrando (ver
    // Bar.qml): se mapea solo en la pantalla que lo abrio.
    visible: (root.opened || root.closing)
        && root.menuState
        && root.menuState.activeScreen === root.menuScreen
    anchors { top: true; left: true; right: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    focusable: root.active
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.active
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    onOpenedChanged: {
        if (root.opened) {
            root.closing = false;
            closeTimer.stop();
            categoryTransition.stop();
            root.displayedCategory = root.category;
            root.markVisited(root.category);
            if (root.category === "calendario" && calendarLoader.item && typeof calendarLoader.item.resetToToday === "function")
                calendarLoader.item.resetToToday();
        } else {
            root.closing = true;
            closeTimer.restart();
        }
    }

    Timer {
        id: closeTimer
        interval: root.animClose + 20
        onTriggered: {
            root.closing = false;
            if (root.menuState
                    && typeof root.menuState.finishClose === "function")
                root.menuState.finishClose();
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.active && !root.overlayOpen
        onActivated: root.close()
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.close()
    }

    Item {
        id: card
        // Posición entera: centrar a medio píxel hacía que la textura de
        // la capa Liquid Glass se remuestreara torcida y las esquinas
        // redondeadas salieran a veces como mordidas.
        x: Math.round((parent.width - width) / 2 * ShellLayout.uiScale)
            / ShellLayout.uiScale
        y: Math.round((parent.height - height) / 2 * ShellLayout.uiScale)
            / ShellLayout.uiScale
        // Tamaño ajustado a la rejilla de píxeles físicos: a escala
        // fraccionaria un ancho que no cae en píxel entero hacía que la
        // textura de la capa del shader pintara una línea recta en un
        // borde de la tarjeta.
        width: Math.round(root.cardWidth * ShellLayout.uiScale)
            / ShellLayout.uiScale
        height: Math.round(root.cardHeight * ShellLayout.uiScale)
            / ShellLayout.uiScale
        opacity: root.active ? 1 : 0
        scale: root.active ? 1 : 0.92
        transformOrigin: Item.Center

        Behavior on opacity {
            NumberAnimation {
                duration: root.active ? 200 : root.animClose
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: root.active ? root.animOpen : root.animClose
                easing.type: root.active ? Easing.OutBack : Easing.InCubic
                easing.overshoot: 1.2
            }
        }

        transform: Translate {
            y: root.active ? 0 : 14
            Behavior on y {
                NumberAnimation {
                    duration: root.active ? root.animOpen : root.animClose
                    easing.type: root.active ? Easing.OutBack : Easing.InCubic
                    easing.overshoot: 1.2
                }
            }
        }

        Item {
            id: cardBounds
            anchors.fill: parent
        }

        RectangularShadow {
            anchors.fill: parent
            visible: false && Theme.liquidGlass
                && !GameMode.active
            radius: ShellLayout.retroRadius(24)
            blur: 32
            offset: Qt.vector2d(0, 10)
            color: Qt.rgba(0, 0, 0, 0.35)
        }

        // En Liquid Glass el MultiEffect se destruye: si apunta a la misma
        // tarjeta que lleva el shader, comparte su textura y la encoge con
        // shadowScale (la tarjeta dejaría de cubrir su tamaño real).
        Loader {
            active: !Theme.liquidGlass && !Theme.comic && !GameMode.active
            anchors.fill: parent

            sourceComponent: Component {
                MultiEffect {
                    id: cardFx
                    source: cardSurface
                    anchors.fill: parent
                    blurMax: 16
                    shadowEnabled: true
                    shadowColor: "black"
                    shadowOpacity: 0.38
                    shadowBlur: 0.5
                    shadowScale: 0.97
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 16
                }
            }
        }

        Rectangle {
            id: cardSurface
            anchors.fill: parent
            radius: ShellLayout.retroRadius(24)
            color: Theme.surface
            // El filo de énfasis lo pinta ShellOutline (trazo antialiased)
            // en modo normal; aquí queda sólo el contorno estructural fino.
            border.width: (ShellLayout.shellAccentBorder
                && !Theme.liquidGlass) || Theme.liquidGlass || Theme.comic
                ? 0 : 1
            border.color: Theme.m3OutlineVariant
            // Normal: la dibuja el MultiEffect con su sombra. Liquid Glass:
            // esta capa hace de máscara del shader y la sombra la pone
            // RectangularShadow.
            visible: Theme.liquidGlass || Theme.comic || GameMode.active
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
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: Qt.darker(Theme.m3Primary, 2.3)
                    outline: 3.5
                    dotAmount: 0.4
                }
            }

            property Component pixelEffect: Component {
                PixelSurface {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: Qt.darker(Theme.m3Primary, 2.3)
                    outline: 3.5
                    dither: 0.55
                }
            }

            property Component acuarelaEffect: Component {
                AcuarelaSurface {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: Qt.darker(Theme.m3Primary, 2.3)
                    outline: 3.5
                    wash: 0.65
                }
            }

            property Component crtEffect: Component {
                CrtSurface {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: "#000000"
                    outline: 2.5
                    scan: 0.7
                    grille: 0.55
                }
            }

            property Component telaEffect: Component {
                TelaSurface {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: Qt.darker(Theme.m3Primary, 2.3)
                    outline: 3.5
                }
            }

            property Component nebulaEffect: Component {
                NebulaSurface {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: Qt.darker(Theme.m3Primary, 2.3)
                    outline: 1.8
                }
            }

            property Component nevadaEffect: Component {
                NevadaSurface {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    fill: Qt.darker(Theme.m3Primary, 2.3)
                    outline: 2
                }
            }

            property Component liquidEffect: Component {
                LiquidGlass {
                    uW: cardSurface.width
                    uH: cardSurface.height
                    glassAlpha: 0.68
                }
            }
        }

        // ── Fondo ambiental de Música ──────────────────────────────────
        // Vive en la tarjeta, no en MusicPanel: el panel sólo ocupa el
        // área de contenido y el fondo se cortaba en el rail y los
        // márgenes. Se recorta al radio de la tarjeta y se desvanece al
        // cambiar de categoría. En compacto se mantiene como resplandor
        // central detrás del álbum y de las barras.
        ClippingRectangle {
            id: musicAmbient
            anchors.fill: parent
            radius: ShellLayout.retroRadius(24)
            color: "transparent"
            readonly property bool compactAmbient: root.category === "musica"
                && musicLoader.item && musicLoader.item.compact
            opacity: root.category === "musica"
                && musicLoader.item
                && musicLoader.item.ambientActive ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: root.animOpen
                    easing.type: Easing.OutCubic
                }
            }

            // El fundido cruzado evita que el fondo salte de golpe al
            // cambiar de pista; se desenfoca ya compuesto.
            CrossfadeImage {
                id: musicAmbientImage
                anchors.fill: parent
                anchors.margins: -80
                source: root.category === "musica" && musicLoader.item
                    ? musicLoader.item.ambientSource : ""
                decodeSize: 320
                duration: 520
                opacity: Theme.lightSurface
                    ? (musicAmbient.compactAmbient ? 0.20 : 0.14)
                    : (musicAmbient.compactAmbient ? 0.72 : 0.55)
                layer.enabled: musicAmbient.opacity > 0
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blur: 1.0
                    blurMax: 110
                    saturation: 0.35
                }
            }

            // Modo normal: oscurecido hacia la derecha para que la letra
            // flotante se lea sobre el fondo.
            Rectangle {
                anchors.fill: parent
                visible: !musicAmbient.compactAmbient
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0.0
                        color: Qt.alpha(Theme.surface,
                            Theme.lightSurface ? 0.0 : 0.12)
                    }
                    GradientStop {
                        position: 0.42
                        color: Qt.alpha(Theme.surface,
                            Theme.lightSurface ? 0.55 : 0.28)
                    }
                    GradientStop {
                        position: 1.0
                        color: Qt.alpha(Theme.surface,
                            Theme.lightSurface ? 1.0 : 0.92)
                    }
                }
            }

            // Modo compacto: mismo resplandor ambiental, pero simétrico y
            // oscurecido hacia los bordes; el centro queda iluminado tras
            // la carátula y las barras.
            Rectangle {
                anchors.fill: parent
                visible: musicAmbient.compactAmbient
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0.0
                        color: Qt.alpha(Theme.surface,
                            Theme.lightSurface ? 0.72 : 0.86)
                    }
                    GradientStop {
                        position: 0.24
                        color: Qt.alpha(Theme.surface,
                            Theme.lightSurface ? 0.22 : 0.20)
                    }
                    GradientStop {
                        position: 0.5
                        color: Qt.alpha(Theme.surface, 0.0)
                    }
                    GradientStop {
                        position: 0.76
                        color: Qt.alpha(Theme.surface,
                            Theme.lightSurface ? 0.22 : 0.20)
                    }
                    GradientStop {
                        position: 1.0
                        color: Qt.alpha(Theme.surface,
                            Theme.lightSurface ? 0.72 : 0.86)
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                visible: musicAmbient.compactAmbient
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop {
                        position: 0.0
                        color: Qt.alpha(Theme.surface,
                            Theme.lightSurface ? 0.42 : 0.52)
                    }
                    GradientStop {
                        position: 0.28
                        color: Qt.alpha(Theme.surface, 0.0)
                    }
                    GradientStop {
                        position: 0.68
                        color: Qt.alpha(Theme.surface, 0.0)
                    }
                    GradientStop {
                        position: 1.0
                        color: Qt.alpha(Theme.surface,
                            Theme.lightSurface ? 0.65 : 0.78)
                    }
                }
            }
        }

        // El borde de la tarjeta queda encima del fondo ambiental: el
        // estructural fino y, sobre él, el filo de énfasis, para que en
        // Música no quede detrás del fondo dinámico ni se vea a trozos.
        Rectangle {
            anchors.fill: parent
            radius: ShellLayout.retroRadius(24)
            color: "transparent"
            border.width: 1
            border.color: Theme.m3OutlineVariant
            opacity: musicAmbient.opacity
        }

        // Filo de énfasis con las esquinas lisas: el border del Rectangle
        // se pixela en las curvas. En Liquid Glass no existe (prohibido).
        ShellOutline {
            anchors.fill: parent
            radius: cardSurface.radius
            outlineColor: Theme.shellOutlineColor
            outlineWidth: Theme.shellOutlineWidth
            visible: ShellLayout.shellAccentBorder && !Theme.liquidGlass
        }

        // Evita que un clic en el fondo de la tarjeta cierre el menú.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: {}
        }

        Rectangle {
            id: rail
            x: root.railInset
            y: root.railInset
            width: root.railWidth - 2 * root.railInset
            height: parent.height - 2 * root.railInset
            radius: ShellLayout.retroRadius(18)
            color: "transparent"

            GlassCard {
                anchors.fill: parent
                radius: rail.radius
                fill: Theme.chip
                bevel: 6
            }

            Column {
                anchors {
                    top: parent.top
                    topMargin: 12
                    horizontalCenter: parent.horizontalCenter
                }
                spacing: 3

                Repeater {
                    model: root.categories
                    delegate: RailButton {
                        icon: modelData.icon || ""
                        glyph: modelData.glyph || ""
                        selected: root.category === modelData.key
                        onActivated: {
                            if (root.menuState)
                                root.menuState.category = modelData.key;
                        }

                        // Rail en cascada: los botones desfazan 45 ms; al cerrar
                        // el desfase vale cero.
                        opacity: root.active ? 1 : 0
                        Behavior on opacity {
                            SequentialAnimation {
                                PauseAnimation {
                                    duration: root.active ? index * 45 : 0
                                }
                                NumberAnimation {
                                    duration: root.active ? root.animOpen : root.animClose
                                    easing.type: root.active ? Easing.OutQuint : Easing.OutCubic
                                }
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: contentArea
            anchors {
                left: rail.right
                right: parent.right
                top: parent.top
                bottom: parent.bottom
                leftMargin: 20 + root.railInset
                rightMargin: 20
                topMargin: 18
                bottomMargin: 18
            }

            Item {
                id: panelTransition
                anchors.fill: parent
                transformOrigin: Item.Center

                // El contenido acompana la tarjeta: fundido con lift
                // propio al abrir; al cambiar de seccion ya esta asentado.
                Item {
                    id: panelHost
                    anchors.fill: parent
                    opacity: root.active ? 1 : 0
                    transform: Translate {
                        y: root.active ? 0 : 16
                        Behavior on y {
                            NumberAnimation {
                                duration: root.active ? root.animOpen : root.animClose
                                easing.type: root.active ? Easing.OutQuint : Easing.OutCubic
                            }
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: root.active ? root.animOpen : root.animClose
                            easing.type: root.active ? Easing.OutQuint : Easing.OutCubic
                        }
                    }

                Loader {
                    anchors.fill: parent
                    asynchronous: true
                    active: root.visitedCategories["rapidas"] === true
                    visible: root.displayedCategory === "rapidas"
                    sourceComponent: quickComponent
                }
                Loader {
                    id: calendarLoader
                    anchors.fill: parent
                    asynchronous: true
                    active: root.visitedCategories["calendario"] === true
                    visible: root.displayedCategory === "calendario"
                    sourceComponent: calendarComponent
                }
                Loader {
                    id: musicLoader
                    anchors.fill: parent
                    asynchronous: true
                    active: root.visitedCategories["musica"] === true
                    visible: root.displayedCategory === "musica"
                    sourceComponent: musicComponent
                }
                Loader {
                    anchors.fill: parent
                    asynchronous: true
                    active: root.visitedCategories["audio"] === true
                    visible: root.displayedCategory === "audio"
                    sourceComponent: audioComponent
                }
                Loader {
                    anchors.fill: parent
                    asynchronous: true
                    active: root.visitedCategories["energia"] === true
                    visible: root.displayedCategory === "energia"
                    sourceComponent: energyComponent
                }
                Loader {
                    anchors.fill: parent
                    asynchronous: true
                    active: root.visitedCategories["diseno"] === true
                    visible: root.displayedCategory === "diseno"
                    sourceComponent: designComponent
                }
                Loader {
                    anchors.fill: parent
                    asynchronous: true
                    active: root.visitedCategories["sistema"] === true
                    visible: root.displayedCategory === "sistema"
                    sourceComponent: systemComponent
                }
                Loader {
                    anchors.fill: parent
                    asynchronous: true
                    active: root.visitedCategories["configs"] === true
                    visible: root.displayedCategory === "configs"
                    sourceComponent: configComponent
                }
                Loader {
                    anchors.fill: parent
                    asynchronous: true
                    active: root.visitedCategories["modulos"] === true
                    visible: root.displayedCategory === "modulos"
                    sourceComponent: modulesComponent
                }
                Loader {
                    anchors.fill: parent
                    asynchronous: true
                    active: root.visitedCategories["niri-configs"] === true
                    visible: root.displayedCategory === "niri-configs"
                    sourceComponent: niriConfigsComponent
                }
                }
            }

            // Cambio de categoría: sale desvaneciéndose hacia el lado
            // contrario al avance y entra desde el lado del avance, con
            // un respiro de escala. Corto a propósito (70 + 150 ms): a
            // 340 ms se sentía lento. El fondo ambiental de Música ya se
            // desvanece por su cuenta en paralelo.
            SequentialAnimation {
                id: categoryTransition

                ParallelAnimation {
                    NumberAnimation {
                        target: panelTransition
                        property: "opacity"
                        to: 0
                        duration: GameMode.active ? 0 : 70
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: panelTransition
                        property: "x"
                        to: -root.categoryDirection * 14
                        duration: GameMode.active ? 0 : 70
                        easing.type: Easing.InCubic
                    }
                    NumberAnimation {
                        target: panelTransition
                        property: "scale"
                        to: 0.99
                        duration: GameMode.active ? 0 : 70
                        easing.type: Easing.InCubic
                    }
                }
                ScriptAction {
                    script: {
                        root.displayedCategory = root.category;
                        panelTransition.x = root.categoryDirection * 16;
                    }
                }
                ParallelAnimation {
                    NumberAnimation {
                        target: panelTransition
                        property: "opacity"
                        to: 1
                        duration: GameMode.active ? 0 : 150
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: panelTransition
                        property: "x"
                        to: 0
                        duration: GameMode.active ? 0 : 150
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: panelTransition
                        property: "scale"
                        to: 1
                        duration: GameMode.active ? 0 : 150
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Component {
                id: quickComponent
                QuickSettingsPanel {
                    anchors.fill: parent
                    quickState: root.quickState
                    active: root.active && root.displayedCategory === "rapidas"
                    cpuUsage: root.cpuUsage
                    ramUsage: root.ramUsage
                    gpuUsage: root.gpuUsage
                    swapUsage: root.swapUsage
                    networkUsage: root.networkUsage
                    temperature: root.temperature
                    onPowerRequested: root.powerRequested()
                }
            }

            Component {
                id: niriConfigsComponent
                NiriConfigsPanel {
                    anchors.fill: parent
                }
            }

            Component {
                id: calendarComponent
                CalendarPanel {
                    anchors.fill: parent
                    notificationHistory: root.notificationHistory
                    quickState: root.quickState
                    onNotificationActivated: root.openNotificationApp(entry)
                    onOverlayChanged: (open) => root.overlayOpen = open
                }
            }

            Component {
                id: musicComponent
                MusicPanel {
                    anchors.fill: parent
                    musicSettings: root.musicSettings
                    active: root.active && root.displayedCategory === "musica"
                }
            }

            Component {
                id: audioComponent
                AudioPanel {
                    anchors.fill: parent
                }
            }

            Component {
                id: energyComponent
                EnergyPanel {
                    anchors.fill: parent
                    quickState: root.quickState
                    active: root.active && root.displayedCategory === "energia"
                }
            }

            Component {
                id: systemComponent
                SystemMonitorPanel {
                    anchors.fill: parent
                    cpu: root.cpuUsage
                    ram: root.ramUsage
                    gpu: root.gpuUsage
                    swap: root.swapUsage
                    network: root.networkUsage
                    temperature: root.temperature
                    cpuModel: root.cpuModel
                    samples: root.metricSamples
                    resources: root.resources
                }
            }

            Component {
                id: configComponent
                ShellConfigPanel {
                    anchors.fill: parent
                }
            }

            Component {
                id: modulesComponent
                ModulesPanel {
                    anchors.fill: parent
                }
            }

            Component {
                id: designComponent
                DesignPanel {
                    anchors.fill: parent
                    musicSettings: root.musicSettings
                }
            }
        }
    }

    Process {
        id: openAppProc
    }
}

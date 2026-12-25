import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../icons"
import "../icons/BarIcons.js" as BarIcons
import "../../theme"
import "../../components"

// Menú de sesión tipo Android: acciones circulares sin tarjeta ni etiquetas.
// La capa oscura cubre todas las pantallas; los botones sólo aparecen en la
// pantalla cuya barra abrió el menú.
PanelWindow {
    id: root

    required property var menuState
    // Pantalla que instancia este menú (la de su barra). Se pasa como
    // valor plano: la propiedad `screen` de la ventana se re-resuelve al
    // mapearse y, si `visible` depende de ella, Qt avisa de un ciclo.
    required property var menuScreen

    readonly property bool opened: menuState ? menuState.opened : false
    // El Loader de la barra monta esta ventana al abrir. Sin `armed` nacería
    // ya con `active` en true y los Behavior de entrada no tendrían ninguna
    // transición que animar; se enciende un turno después del montaje.
    property bool armed: false
    readonly property bool active: armed && opened
        && menuState
        && menuState.activeScreen === screen
    property bool closing: false
    readonly property int animDuration: 260
    // Lenguaje unificado de apertura/cierre (ver tests/test_menus_animacion.py):
    // el farewell conserva animDuration, abrir/cerrar usan su propia pareja.
    readonly property int animOpen: 260
    readonly property int animClose: 170
    // Velo suave: deja lucir el escritorio desenfocado por KWin detrás.
    readonly property real scrimOpacity: 0.32
    property real entryBlur: root.active ? 0 : 1
    readonly property int farewellHold: 900
    Behavior on entryBlur {
        NumberAnimation {
            duration: root.active ? root.animOpen : root.animClose
            easing.type: Easing.OutQuart
        }
    }
    readonly property int typeInterval: 70
    readonly property int farewellFontSize: Math.round(Math.min(78, Math.max(44, width * 0.04)))
    property bool farewell: false
    property bool farewellVisible: false
    property string farewellMessage: ""
    property string pendingAction: ""
    property int typedChars: 0
    // Velo y tinta de la despedida: el velo siempre sale oscuro y el texto
    // claro, con los tokens del tema activo, para conservar contraste en
    // perfiles claros y oscuros.
    readonly property color scrimColor: Theme.lightSurface
        ? Theme.m3OnSurface
        : Theme.m3SurfaceContainerLowest
    readonly property color farewellInk: Theme.lightSurface
        ? Theme.m3SurfaceContainerLowest
        : Theme.m3OnSurface
    readonly property string farewellFontFamily: "Noto Serif CJK JP"
    readonly property var farewellMessages: ({
        "lock": "あまり遅くならないで",
        "logout": "またね",
        "suspend": "おやすみ",
        "shutdown": "またあとでね",
        "reboot": "またすぐ会おう"
    })

    function beginAction(key) {
        if (!active || farewell)
            return;
        const message = farewellMessages[key];
        if (!message)
            return;
        pendingAction = key;
        farewellMessage = message;
        farewell = true;
        farewellVisible = false;
        typedChars = 0;
        typingTimer.stop();
        farewellActionTimer.stop();
        farewellTextTimer.restart();
    }

    function cancelFarewell() {
        farewellTextTimer.stop();
        typingTimer.stop();
        farewellActionTimer.stop();
        farewell = false;
        farewellVisible = false;
        farewellMessage = "";
        pendingAction = "";
        typedChars = 0;
    }

    function executePending() {
        const key = pendingAction;
        pendingAction = "";
        if (key)
            runAction(key);
    }

    Timer {
        id: farewellTextTimer
        interval: root.animDuration
        onTriggered: {
            if (!root.farewell)
                return;
            root.farewellVisible = true;
            root.typedChars = 0;
            typingTimer.restart();
        }
    }

    Timer {
        id: typingTimer
        interval: root.typeInterval
        repeat: true
        onTriggered: {
            if (root.typedChars < root.farewellMessage.length) {
                root.typedChars += 1;
                if (root.typedChars >= root.farewellMessage.length) {
                    stop();
                    farewellActionTimer.start();
                }
            } else {
                stop();
                farewellActionTimer.start();
            }
        }
    }

    Timer {
        id: farewellActionTimer
        interval: root.farewellHold
        onTriggered: root.executePending()
    }

    function enterOpened() {
        closing = false;
        closeTimer.stop();
        farewellTextTimer.stop();
        typingTimer.stop();
        farewellActionTimer.stop();
        farewell = false;
        farewellVisible = false;
        farewellMessage = "";
        pendingAction = "";
        typedChars = 0;
        scrim.opacity = 0;
        Qt.callLater(function() {
            if (root.opened)
                scrim.opacity = root.scrimOpacity;
        });
    }

    Component.onCompleted: {
        // Si el Loader monta la ventana ya abierta, onOpenedChanged no
        // dispara: se aplica aquí el estado inicial y se arma un turno
        // después para que la entrada tenga transición que animar.
        if (root.opened)
            root.enterOpened();
        Qt.callLater(function() { root.armed = true; });
    }

    onOpenedChanged: {
        if (opened) {
            enterOpened();
        } else {
            cancelFarewell();
            scrim.opacity = 0;
            closing = true;
            closeTimer.restart();
        }
    }

    Timer {
        id: closeTimer
        interval: root.animClose + 20
        onTriggered: {
            root.closing = false;
            if (root.menuState && typeof root.menuState.finishClose === "function")
                root.menuState.finishClose();
        }
    }


    function runAction(key) {
        let command = null;
        if (key === "lock") {
            command = ["loginctl", "lock-session"];
        } else if (key === "logout") {
            command = ["caparazon-wm", "logout"];
        } else if (key === "suspend") {
            command = ["systemctl", "suspend"];
        } else if (key === "shutdown") {
            command = ["systemctl", "poweroff"];
        } else if (key === "reboot") {
            command = ["systemctl", "reboot"];
        }
        if (!command)
            return;

        menuState.close();
        Qt.callLater(function() { Quickshell.execDetached(command); });
    }

    // La ventana vive solo mientras el menu esta abierto o cerrando (ver
    // Bar.qml): se mapea solo en la pantalla que lo abrio.
    visible: (opened || closing || (menuState && menuState.closing))
        && root.menuState
        && root.menuState.activeScreen === root.menuScreen
    anchors { top: true; left: true; right: true; bottom: true }
    // Ignora las zonas exclusivas de barra/dock: así la capa cubre el
    // monitor completo, no sólo el área de trabajo.
    // ExclusionMode.Ignore usa -1 como centinela, pero Quickshell 0.3.2
    // lo escala con QT_SCALE_FACTOR y a DPR < 1 llega a KWin como 0
    // ("respetar exclusivas"). -2 conserva el signo en todas las escalas.
    exclusiveZone: -2
    aboveWindows: true
    focusable: active
    color: "transparent"
    // Desenfoque del escritorio detrás del scrim (ext-background-effect-v1).
    // Aquí es deliberado: el scrim a pantalla completa se apoya en el
    // escritorio desenfocado y semitransparente para que el fondo se note.
    // En AppMenu y SecondMenu no va.
    BackgroundEffect.blurRegion: Region {
        x: 0
        y: 0
        width: root.width
        height: root.height
    }
    // Por encima de barra, dock y popups.
    WlrLayershell.layer: WlrLayer.Overlay
    // Scope reconocido por KWin: "utility" queda fuera del WindowHeap de
    // Overview y evita slidingnotifications, que deslizaría el menú al mapear.
    WlrLayershell.namespace: "utility"
    // Foco exclusivo para que Escape funcione sin tener que hacer clic dentro.
    WlrLayershell.keyboardFocus: root.active
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    Shortcut {
        sequence: "Escape"
        enabled: root.active
        onActivated: root.menuState.close()
    }

    // Scrim global: oscurece todas las pantallas y captura el clic fuera.
    Rectangle {
        id: scrim
        anchors.fill: parent
        color: root.scrimColor
        opacity: 0
        Behavior on opacity {
            NumberAnimation {
                duration: root.farewell
                    ? root.animDuration
                    : (root.opened ? root.animOpen : root.animClose)
                easing.type: Easing.OutQuart
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.opened
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: root.menuState.close()
    }

    Item {
        id: content
        anchors.fill: parent
        visible: root.opened || root.closing
            || (root.menuState && root.menuState.closing)
        enabled: root.active && !root.farewell
        opacity: root.farewell ? 0 : (root.active ? 1 : 0)

        Behavior on opacity {
            NumberAnimation {
                duration: root.farewell
                    ? root.animDuration
                    : (root.active ? root.animOpen : root.animClose)
                easing.type: Easing.OutQuart
            }
        }

        Row {
            id: actionsRow
            anchors.centerIn: parent
            spacing: 36

            // Aparición en fundido: el icono se desenfoca y aclara a la vez,
            // sin desplazamiento vertical desde abajo.
            layer.enabled: true
            layer.effect: MultiEffect {
                blurEnabled: root.entryBlur > 0.01
                blur: root.entryBlur
                blurMax: 28
            }

            Repeater {
                model: [
                    { key: "lock" },
                    { key: "logout" },
                    { key: "suspend" },
                    { key: "shutdown" },
                    { key: "reboot" }
                ]

                delegate: Item {
                    id: action

                    required property var modelData
                    // El circulo de fondo sale de las superficies de control
                    // del perfil (chip en reposo, foco al pasar el ratón).
                    property color iconColor: actionHover.hovered
                        ? Theme.m3Primary
                        : Theme.iconTintMuted

                    Behavior on iconColor {
                        ColorAnimation {
                            duration: Theme.durFast
                            easing.type: Easing.OutQuart
                        }
                    }

                    width: 128
                    height: 128
                    scale: actionMouse.pressed ? 0.90
                        : actionHover.hovered ? 1.10 : 1
                    transformOrigin: Item.Center

                    transform: Translate {
                        y: actionHover.hovered && !actionMouse.pressed ? -3 : 0
                        Behavior on y {
                            NumberAnimation {
                                duration: Theme.durFast
                                easing.type: Easing.OutQuart
                            }
                        }
                    }

                    Behavior on scale {
                        SpringAnimation {
                            spring: 4.2
                            damping: 0.42
                            mass: 1
                            epsilon: 0.005
                        }
                    }

                    LineIcon {
                        id: actionLineIcon
                        anchors.centerIn: parent
                        name: BarIcons.sessionLineName(modelData.key)
                        size: 150
                        color: action.iconColor
                    }

                    // Respaldo temático si algún día falta el SVG lineal.
                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 150
                        source: IconResolver.firstOf(BarIcons.sessionNames(modelData.key))
                        visible: !actionLineIcon.available
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: action.iconColor
                        }
                    }

                    HoverHandler {
                        id: actionHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        id: actionMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.beginAction(modelData.key)
                    }
                }
            }
        }
    }


    // Fase de despedida: los botones se van y aparece una frase en cursiva
    // con un resplandor suave antes de ejecutar la acción.
    Item {
        id: farewellLayer
        anchors.fill: parent
        visible: root.active
        // La despedida también aparece en su sitio con un fundido, sin escala
        // ni deslizamiento vertical.
        opacity: root.farewellVisible ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: 420; easing.type: Easing.OutQuart }
        }

        TextMetrics {
            id: farewellMetrics
            font.family: root.farewellFontFamily
            font.pixelSize: root.farewellFontSize
            text: root.farewellMessage
        }

        Text {
            id: farewellGlow
            x: (parent.width - farewellMetrics.width) / 2
            width: farewellMetrics.width
            anchors.verticalCenter: parent.verticalCenter
            text: farewellText.text
            color: root.farewellInk
            font: farewellText.font
            horizontalAlignment: Text.AlignLeft
            wrapMode: Text.NoWrap
            opacity: 0.55
            layer.enabled: true
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 1.0
            }
        }

        Text {
            id: farewellText
            x: (parent.width - farewellMetrics.width) / 2
            width: farewellMetrics.width
            anchors.verticalCenter: parent.verticalCenter
            text: root.farewellMessage.substring(0, root.typedChars)
            color: root.farewellInk
            font.family: root.farewellFontFamily
            font.pixelSize: root.farewellFontSize
            horizontalAlignment: Text.AlignLeft
            wrapMode: Text.NoWrap
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: Qt.alpha(root.farewellInk, 0.8)
                shadowOpacity: 0.85
                shadowBlur: 0.9
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 0
            }
        }
    }
}

import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../icons"
import "../icons/BarIcons.js" as BarIcons
import "../profile"
import "../secondmenu/Greeting.js" as Greeting
import "../secondmenu/Phrases.js" as Phrases
import "../../theme"
import "../../components"

// Menú de sesión: saludo en japonés según la hora, fecha y cuatro tiles
// grandes con icono y etiqueta, como las de Configs rápidas. Sin letras
// de atajo ni avisos de Escape: sobran. La capa oscura cubre todas las
// pantallas; el contenido sólo aparece en la pantalla cuya barra abrió
// el menú.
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
    readonly property int farewellHold: 1800
    readonly property int typeInterval: 95
    readonly property int farewellFontSize: Math.round(Math.min(78, Math.max(44, width * 0.04)))
    property bool farewell: false
    property bool farewellVisible: false
    property string farewellMessage: ""
    property string pendingAction: ""
    property int typedChars: 0
    readonly property string farewellFontFamily: "Noto Serif CJK JP"
    readonly property var farewellMessages: ({
        "lock": "あまり遅くならないでね",
        "logout": "またね、すぐ戻ってきてね",
        "shutdown": "明日待ってるね",
        "reboot": "すぐ会おうね"
    })
    readonly property var farewellSubtitles: ({
        "lock": "No te tardes mucho",
        "logout": "Nos vemos, espero que vuelvas rápido",
        "shutdown": "Te esperaré mañana",
        "reboot": "Nos vemos pronto"
    })
    property string farewellSubtitle: ""
    property int selectedIndex: 0
    // Avance de la ventana de arrepentimiento: mientras la barrita no se
    // llena, un clic o Escape cancela la acción y regresa a las tiles.
    property real farewellProgress: 0

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    ProfileService {
        id: profile
    }

    readonly property var dailyPhrase: Phrases.phraseFor(clock.date)

    readonly property string dateText: {
        const days = ["domingo", "lunes", "martes", "miércoles",
            "jueves", "viernes", "sábado"];
        const months = ["enero", "febrero", "marzo", "abril", "mayo",
            "junio", "julio", "agosto", "septiembre", "octubre",
            "noviembre", "diciembre"];
        const d = clock.date;
        let hours = d.getHours();
        const suffix = hours >= 12 ? "P.M." : "A.M.";
        hours = hours % 12;
        if (hours === 0)
            hours = 12;
        const minutes = d.getMinutes() < 10
            ? "0" + d.getMinutes() : "" + d.getMinutes();
        return days[d.getDay()] + " " + d.getDate() + " de "
            + months[d.getMonth()] + " · " + hours + ":" + minutes
            + " " + suffix;
    }

    function beginAction(key) {
        if (!active || farewell)
            return;
        const message = farewellMessages[key];
        if (!message)
            return;
        pendingAction = key;
        farewellMessage = message;
        farewellSubtitle = farewellSubtitles[key] || "";
        farewell = true;
        farewellVisible = false;
        typedChars = 0;
        typingTimer.stop();
        farewellActionTimer.stop();
        farewellTextTimer.restart();
        farewellProgress = 0;
        farewellProgressAnim.duration = root.animDuration
            + message.length * root.typeInterval + root.farewellHold;
        farewellProgressAnim.restart();
    }

    // Contingencia: arrepentirse mientras se escribe la frase. Cancela la
    // acción pendiente y regresa a las tiles, sin cerrar el menú.
    function cancelToMenu() {
        if (!root.farewell)
            return;
        farewellProgressAnim.stop();
        root.cancelFarewell();
    }

    NumberAnimation {
        id: farewellProgressAnim
        target: root
        property: "farewellProgress"
        from: 0
        to: 1
        easing.type: Easing.Linear
    }

    function cancelFarewell() {
        farewellProgressAnim.stop();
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
                scrim.opacity = 0.66;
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
    visible: (opened || closing)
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
    // escritorio desenfocado. En AppMenu y SecondMenu no va.
    BackgroundEffect.blurRegion: Region { item: root.contentItem }
    // Por encima de barra, dock y popups.
    WlrLayershell.layer: WlrLayer.Overlay
    // Foco exclusivo para que Escape funcione sin tener que hacer clic dentro.
    WlrLayershell.keyboardFocus: root.active
        ? WlrKeyboardFocus.Exclusive
        : WlrKeyboardFocus.None

    Shortcut {
        sequence: "Escape"
        enabled: root.active
        onActivated: {
            if (root.farewell)
                root.cancelToMenu();
            else
                root.menuState.close();
        }
    }

    Shortcut {
        sequence: "Left"
        enabled: root.active && !root.farewell
        onActivated: root.selectedIndex = Math.max(0, root.selectedIndex - 1)
    }

    Shortcut {
        sequence: "Right"
        enabled: root.active && !root.farewell
        onActivated: root.selectedIndex = Math.min(3, root.selectedIndex + 1)
    }

    Shortcut {
        sequence: "Return"
        enabled: root.active && !root.farewell
        onActivated: root.beginAction(
            ["lock", "logout", "shutdown", "reboot"][root.selectedIndex])
    }

    // Scrim global: oscurece todas las pantallas y captura el clic fuera.
    Rectangle {
        id: scrim
        anchors.fill: parent
        color: "#000000"
        opacity: 0
        Behavior on opacity {
            NumberAnimation {
                duration: root.farewell
                    ? root.animDuration
                    : (root.opened ? root.animOpen : root.animClose)
                easing.type: Easing.OutCubic
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.opened
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: {
            if (root.farewell)
                root.cancelToMenu();
            else
                root.menuState.close();
        }
    }

    Item {
        id: content
        anchors.fill: parent
        visible: root.opened || root.closing
        enabled: root.active && !root.farewell
        opacity: root.farewell ? 0 : (root.active ? 1 : 0)
        scale: root.farewell ? 0.92 : (root.active ? 1 : 0.92)
        transformOrigin: Item.Center
        transform: Translate {
            y: root.active ? 0 : 14
            Behavior on y {
                NumberAnimation {
                    duration: root.farewell
                        ? root.animDuration
                        : (root.active ? root.animOpen : root.animClose)
                    easing.type: root.active ? Easing.OutQuint : Easing.OutCubic
                }
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: root.active ? 200 : root.animClose
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: root.farewell
                    ? root.animDuration
                    : (root.active ? root.animOpen : root.animClose)
                easing.type: root.active ? Easing.OutBack : Easing.InCubic
                easing.overshoot: 1.2
            }
        }

        Column {
            anchors.centerIn: parent
            // Ancho fijo: el de las tiles. Sin esto la cita larga ensancha
            // la columna y todo el conjunto queda descentrado.
            width: actionsRow.width
            spacing: 40

            Item {
                width: parent.width
                height: headerRow.height

            Row {
                id: headerRow
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 16

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 68
                    height: 68
                    radius: 34
                    color: Qt.alpha(Theme.m3Primary, 0.25)
                    border.width: 2
                    border.color: Theme.m3Primary

                    ClippingRectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: width / 2
                        color: "transparent"

                        Image {
                            anchors.fill: parent
                            source: profile.avatarSource
                            fillMode: Image.PreserveAspectCrop
                            visible: profile.avatarSource.length > 0
                                && status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: profile.avatarSource.length === 0
                            text: (profile.userName || "?")
                                .charAt(0).toUpperCase()
                            color: "#FFFFFF"
                            font.family: Theme.fontUI
                            font.pixelSize: 28
                            font.weight: Font.DemiBold
                        }
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        text: Greeting.greeting(clock.date.getHours())
                            + "、" + profile.userName
                        color: "#FFFFFF"
                        font.family: Theme.fontJP
                        font.pixelSize: 32
                        font.weight: Font.Bold
                    }

                    Text {
                        text: root.dateText
                        color: Qt.rgba(1, 1, 1, 0.72)
                        font.family: Theme.fontUI
                        font.pixelSize: 17
                    }
                }
            }
            }

            Row {
                id: actionsRow
                spacing: 22

                Repeater {
                    model: [
                        { key: "lock",     label: "Bloquear",      delay: 0,
                          icon: "system-lock-screen-symbolic" },
                        { key: "logout",   label: "Cerrar sesión", delay: 55,
                          icon: "system-log-out-symbolic" },
                        { key: "shutdown", label: "Apagar",        delay: 110,
                          icon: "system-shutdown-symbolic" },
                        { key: "reboot",   label: "Reiniciar",     delay: 165,
                          icon: "system-reboot-symbolic" }
                    ]

                    delegate: Item {
                        id: action

                        required property var modelData
                        required property int index
                        readonly property bool selected:
                            root.selectedIndex === action.index

                        width: 176
                        height: 176
                        opacity: root.active ? 1 : 0
                        scale: actionMouse.pressed ? 0.96
                            : action.selected ? 1.03 : 1
                        transformOrigin: Item.Center

                        transform: Translate {
                            y: root.active ? 0 : 18
                            Behavior on y {
                                SpringAnimation {
                                    spring: 4.2
                                    damping: 0.42
                                    mass: 1
                                    epsilon: 0.005
                                }
                            }
                        }

                        Behavior on opacity {
                            SequentialAnimation {
                                PauseAnimation {
                                    duration: action.modelData.delay
                                }
                                NumberAnimation {
                                    duration: root.animDuration
                                    easing.type: Easing.OutCubic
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

                        GlassCard {
                            anchors.fill: parent
                            radius: ShellLayout.retroRadius(32)
                            fill: Qt.alpha(Theme.surface, 0.92)
                            active: action.selected
                        }

                        // La seleccionada se marca con el acento sin
                        // romper el shader del estilo.
                        Rectangle {
                            anchors.fill: parent
                            radius: ShellLayout.retroRadius(32)
                            color: "transparent"
                            border.width: 3
                            border.color: Theme.m3Primary
                            opacity: action.selected ? 1 : 0

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Theme.durFast
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 14

                            IconImage {
                                anchors.horizontalCenter: parent.horizontalCenter
                                implicitSize: 54
                                source: IconResolver.firstOf(
                                    [action.modelData.icon].concat(
                                        BarIcons.sessionNames(
                                            action.modelData.key)))
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    colorization: 1.0
                                    colorizationColor: action.selected
                                        ? Theme.m3Primary
                                        : Theme.iconTintMuted
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: action.modelData.label
                                color: action.selected
                                    ? Theme.m3Primary : Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 17
                                font.weight: Font.DemiBold
                            }
                        }

                        HoverHandler {
                            id: actionHover
                            cursorShape: Qt.PointingHandCursor
                            onHoveredChanged: if (hovered)
                                root.selectedIndex = action.index
                        }

                        MouseArea {
                            id: actionMouse
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.beginAction(action.modelData.key)
                        }
                    }
                }
            }

            Column {
                width: actionsRow.width
                spacing: 7

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "«" + root.dailyPhrase.quote + "»"
                    color: Qt.rgba(1, 1, 1, 0.88)
                    font.family: Theme.fontUI
                    font.pixelSize: 19
                    font.weight: Font.Medium
                    font.italic: true
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "— " + root.dailyPhrase.character
                        + " · " + root.dailyPhrase.series
                    color: Theme.m3Primary
                    font.family: Theme.fontUI
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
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
        opacity: root.farewellVisible ? 1 : 0
        scale: root.farewellVisible ? 1 : 0.94
        transformOrigin: Item.Center

        Behavior on opacity {
            NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.03 }
        }

        transform: Translate {
            y: root.farewellVisible ? 0 : 12
            Behavior on y {
                NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
            }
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
            color: "#FFFFFF"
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
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: root.farewellFontSize * 0.95
            text: root.farewellSubtitle
            color: Qt.rgba(1, 1, 1, 0.78)
            font.family: Theme.fontUI
            font.pixelSize: 19
            opacity: root.farewellVisible
                && root.typedChars >= root.farewellMessage.length ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: 380; easing.type: Easing.OutCubic }
            }
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: root.farewellFontSize * 1.55
            spacing: 10
            opacity: root.farewellVisible ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: 380; easing.type: Easing.OutCubic }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 190
                height: 3
                radius: 1.5
                color: Qt.rgba(1, 1, 1, 0.22)

                Rectangle {
                    width: parent.width * root.farewellProgress
                    height: parent.height
                    radius: parent.radius
                    color: Qt.rgba(1, 1, 1, 0.85)
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "clic para cancelar"
                color: Qt.rgba(1, 1, 1, 0.55)
                font.family: Theme.fontUI
                font.pixelSize: 12
            }
        }

        Text {
            id: farewellText
            x: (parent.width - farewellMetrics.width) / 2
            width: farewellMetrics.width
            anchors.verticalCenter: parent.verticalCenter
            text: root.farewellMessage.substring(0, root.typedChars)
            color: "#FFFFFF"
            font.family: root.farewellFontFamily
            font.pixelSize: root.farewellFontSize
            horizontalAlignment: Text.AlignLeft
            wrapMode: Text.NoWrap
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "#CCFFFFFF"
                shadowOpacity: 0.85
                shadowBlur: 0.9
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 0
            }
        }
    }
}

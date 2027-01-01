import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"
import "../icons/BarIcons.js" as BarIcons

// OSD propio: píldora flotante abajo al centro con el shader del estilo
// activo. Sustituye al de KDE (el instalador apaga el suyo en plasmarc).
//
// Escucha los cambios vengan de donde vengan: volumen y micrófono por
// PipeWire (teclas multimedia incluidas) y brillo por la señal
// BrightnessChanged de org.kde.ScreenBrightness, resolviendo el porcentaje
// y la etiqueta del monitor con el puente caparazon-wm. Modo Gaming avisa
// solo cuando se activa o desactiva a mano, no al entrar en pantalla
// completa (ahí el aviso taparía el juego).
//
// Costo: las ventanas viven sin mapear mientras no se muestra nada (sin
// superficie ni contexto GL); el único proceso residente es un
// dbus-monitor filtrado a una sola señal.
Item {
    id: root

    property var secondMenuState: null
    property var appMenuState: null

    property string kind: ""
    property real percent: 0
    property bool muted: false
    property string label: ""

    property bool shown: false
    property bool windowVisible: false
    property bool pendingShow: false
    property var targetScreen: null

    // PipeWire publica los valores iniciales al arrancar; sin este respiro
    // la píldora saludaría en cada inicio de sesión.
    property bool armed: false
    Timer {
        interval: 1500
        running: true
        onTriggered: root.armed = true
    }

    readonly property bool menuOpen:
        (root.secondMenuState && root.secondMenuState.opened)
        || (root.appMenuState && root.appMenuState.opened)

    function show(kind, percent, muted, label) {
        if (!root.armed)
            return;
        // Con un menú abierto el cambio viene de nuestros propios sliders:
        // la píldora duplicaría el aviso. Modo Gaming es la excepción,
        // porque su tile vive dentro del menú.
        if (kind !== "gaming" && root.menuOpen)
            return;
        root.kind = kind;
        root.percent = percent;
        root.muted = muted;
        root.label = label || "";
        if (root.windowVisible) {
            root.shown = true;
            closeTimer.stop();
            hideTimer.restart();
            return;
        }
        // Primera aparición: resolver la pantalla activa antes de mapear,
        // para no parpadear en el monitor equivocado.
        root.pendingShow = true;
        screenQueryTimeout.restart();
        if (!screenQuery.running)
            screenQuery.running = true;
    }

    function reveal() {
        if (!root.pendingShow)
            return;
        root.pendingShow = false;
        screenQueryTimeout.stop();
        root.windowVisible = true;
        root.shown = true;
        hideTimer.restart();
    }

    Timer {
        id: hideTimer
        interval: 1500
        onTriggered: {
            root.shown = false;
            closeTimer.restart();
        }
    }

    Timer {
        id: closeTimer
        interval: 260
        onTriggered: root.windowVisible = false
    }

    Timer {
        id: screenQueryTimeout
        interval: 350
        onTriggered: root.reveal()
    }

    Process {
        id: screenQuery
        command: ["caparazon-wm", "active-output"]
        stdout: StdioCollector {
            onStreamFinished: {
                const name = text.trim();
                let found = null;
                for (let i = 0; i < Quickshell.screens.length; ++i) {
                    if (Quickshell.screens[i].name === name)
                        found = Quickshell.screens[i];
                }
                root.targetScreen = found || ShellLayout.primaryScreen;
                root.reveal();
            }
        }
        onExited: root.reveal()
    }

    // ---- Volumen y micrófono (PipeWire) ----

    PwObjectTracker {
        objects: {
            const list = [];
            if (Pipewire.defaultAudioSink)
                list.push(Pipewire.defaultAudioSink);
            if (Pipewire.defaultAudioSource)
                list.push(Pipewire.defaultAudioSource);
            return list;
        }
    }

    Connections {
        target: Pipewire.defaultAudioSink
            ? Pipewire.defaultAudioSink.audio : null
        function onVolumeChanged() { root.showVolume(); }
        function onMutedChanged() { root.showVolume(); }
    }

    Connections {
        target: Pipewire.defaultAudioSource
            ? Pipewire.defaultAudioSource.audio : null
        function onVolumeChanged() { root.showMic(); }
        function onMutedChanged() { root.showMic(); }
    }

    function showVolume() {
        const audio = Pipewire.defaultAudioSink
            ? Pipewire.defaultAudioSink.audio : null;
        if (!audio)
            return;
        root.show("volume", Math.round(audio.volume * 100), audio.muted, "");
    }

    function showMic() {
        const audio = Pipewire.defaultAudioSource
            ? Pipewire.defaultAudioSource.audio : null;
        if (!audio)
            return;
        root.show("mic", Math.round(audio.volume * 100), audio.muted, "");
    }

    // ---- Brillo (señal de KDE + puente propio) ----

    property string brightnessDisplay: ""
    property bool awaitingBrightnessName: false

    Process {
        id: brightnessWatcher
        running: true
        command: ["dbus-monitor", "--session",
            "type='signal',interface='org.kde.ScreenBrightness',"
            + "member='BrightnessChanged'"]
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("member=BrightnessChanged") !== -1) {
                    root.awaitingBrightnessName = true;
                    return;
                }
                if (!root.awaitingBrightnessName)
                    return;
                const match = line.match(/string "([^"]+)"/);
                if (match) {
                    root.awaitingBrightnessName = false;
                    root.brightnessDisplay = match[1];
                    brightnessDebounce.restart();
                }
            }
        }
        onExited: brightnessWatcherRestart.restart()
    }

    Timer {
        id: brightnessWatcherRestart
        interval: 5000
        onTriggered: brightnessWatcher.running = true
    }

    Timer {
        id: brightnessDebounce
        interval: 60
        onTriggered: {
            if (!brightnessQuery.running)
                brightnessQuery.running = true;
            else
                brightnessDebounce.restart();
        }
    }

    Process {
        id: brightnessQuery
        command: root.brightnessDisplay
            ? ["caparazon-wm", "brightness", "--display",
               "kde:" + root.brightnessDisplay]
            : ["caparazon-wm", "brightness"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const payload = JSON.parse(text);
                    if (payload.available !== true)
                        return;
                    const multi = Array.isArray(payload.displays)
                        && payload.displays.length > 1;
                    root.show("brightness", payload.percent, false,
                        multi ? String(payload.display || "") : "");
                } catch (e) { }
            }
        }
    }

    // ---- Modo Gaming (solo activación manual) ----

    property bool gamingPending: false

    Connections {
        target: GameMode
        function onManualChanged() {
            root.gamingPending = GameMode.manual;
            gamingDelay.restart();
        }
    }

    Timer {
        id: gamingDelay
        interval: 350
        onTriggered: root.show("gaming", root.gamingPending ? 100 : 0,
            false, root.gamingPending
                ? "Modo Gaming activado" : "Modo Gaming desactivado")
    }

    // ---- Píldora ----

    readonly property var iconNames: {
        if (root.kind === "volume")
            return BarIcons.volumeNames(root.muted, root.percent / 100, false);
        if (root.kind === "mic")
            return BarIcons.volumeNames(root.muted, root.percent / 100, true);
        if (root.kind === "brightness")
            return ["display-brightness", "brightness-high", "video-display"];
        return ["input-gaming", "applications-games", "gamepad"];
    }

    Variants {
        model: Quickshell.screens
        delegate: PanelWindow {
            id: osdWindow

            required property var modelData
            screen: modelData
            visible: root.windowVisible
                && (root.targetScreen
                    ? root.targetScreen === modelData
                    : modelData === ShellLayout.primaryScreen)
            anchors { bottom: true; left: true; right: true }
            implicitHeight: 164
            exclusiveZone: -2
            aboveWindows: true
            focusable: false
            color: "transparent"
            // Sin área de entrada: los clics atraviesan la píldora.
            mask: Region { }
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Item {
                id: pill
                width: root.kind === "gaming" ? 330 : 310
                height: 56
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: root.shown ? 88 : 68
                opacity: root.shown ? 1 : 0

                Behavior on opacity {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
                Behavior on anchors.bottomMargin {
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }

                GlassCard {
                    anchors.fill: parent
                    radius: ShellLayout.retroRadius(height / 2)
                    fill: Theme.m3SurfaceContainer
                    comicStrong: true
                    comicOutline: 2
                }

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 20
                    spacing: 14

                    IconImage {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 26
                        source: IconResolver.firstOf(root.iconNames)
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: root.muted
                                ? Theme.textDim : Theme.text
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.kind === "gaming"
                        width: parent.width - 40 - 26 - 14
                        text: root.label
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.kind !== "gaming"
                        width: parent.width - 40 - 26 - 14 - 52 - 14
                        spacing: 4

                        Text {
                            visible: root.label !== ""
                            width: parent.width
                            text: root.label
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            width: parent.width
                            height: 6
                            radius: ShellLayout.retroRadius(height / 2)
                            color: Qt.rgba(Theme.text.r, Theme.text.g,
                                Theme.text.b, 0.18)

                            Rectangle {
                                width: parent.width
                                    * Math.max(0, Math.min(100, root.percent)) / 100
                                height: parent.height
                                radius: parent.radius
                                color: root.muted
                                    ? Theme.textDim : Theme.m3Primary

                                Behavior on width {
                                    NumberAnimation {
                                        duration: 140
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.kind !== "gaming"
                        width: 52
                        horizontalAlignment: Text.AlignRight
                        text: root.muted ? "Silencio"
                            : Math.round(root.percent) + "%"
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: root.muted ? 12 : 15
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }
}

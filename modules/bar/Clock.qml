import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../icons"
import "../../theme"
import "../../components"

// Reloj: hora grande + fecha. Sin fondo propio (lo pone el chip del padre).
// Rueda del ratón: alterna a modo captura (cámara para captura de pantalla y
// videocámara para grabación) con la misma cápsula de la bandeja. Se cierra
// solo a los 10 s sin actividad y muestra un globo al pasar el ratón.
Item {
    id: root

    property bool compact: false
    // Vertical: hora, minutos y AM/PM se apilan en tres líneas dentro del
    // ancho de la barra.
    property bool vertical: false
    // Posición de la barra para orientar el globo de ayuda.
    property bool tipAbove: false
    property bool barAtLeft: false
    // Barra dock: en vertical el modo captura no cabe en la ranura del
    // reloj (la cápsula es mucho más alta que la hora apilada y se
    // encimaba sobre lanzador, escritorios y música). Ahí la cápsula vive
    // en una burbuja hacia el interior, como la bandeja.
    property bool barDock: false
    // Grosor real de la barra que lo acoge (la Barra dock horizontal es
    // 4 px más gruesa); las anclas de opciones/globo lo usan en horizontal.
    property int barThickness: Theme.barHeight
    readonly property bool capturePopupMode: root.vertical && root.barDock
    // Modo captura: muestra los iconos de captura y grabación en lugar del reloj.
    property bool captureMode: false
    // Estado de la grabación en curso.
    property bool recording: false
    property bool recordingPaused: false
    property int elapsedSeconds: 0
    // Opciones de captura.
    property string screenshotMode: "full"
    property int screenshotDelay: 0
    property bool optionsOpen: false
    property var recordCommand: ["caparazon-wm", "record", "start"]

    // Aviso efímero (sustituye al reloj unos segundos).
    property string toastText: ""
    property string toastPath: ""
    property string toastIcon: ""
    property bool toastError: false
    // Cuenta atrás de captura con retardo.
    property int countdown: 0
    property string pendingScreenshotMode: "full"

    // Globo de ayuda
    property Item tipTarget: null
    property string tipText: ""
    property bool tipVisible: false

    signal activated()

    readonly property bool showingToast: root.toastText !== ""

    readonly property var screenshotModes: [
        { key: "full", label: "Pantalla" },
        { key: "window", label: "Ventana" },
        { key: "region", label: "Región" }
    ]

    readonly property var screenshotDelays: [
        { key: 0, label: "Nada" },
        { key: 3, label: "3 s" },
        { key: 5, label: "5 s" }
    ]

    readonly property string screenshotModeLabel:
        root.screenshotMode === "window" ? "ventana activa"
        : (root.screenshotMode === "region" ? "región" : "pantalla completa")

    implicitWidth: root.vertical ? Theme.barHeight
        : (root.showingToast ? toastPill.implicitWidth
            : (root.captureMode ? capturePill.implicitWidth : row.implicitWidth))
    implicitHeight: root.vertical
        ? (root.showingToast ? toastPill.implicitHeight
            : (root.captureMode && !root.capturePopupMode
                ? capturePill.implicitHeight : column.implicitHeight))
        : Theme.barHeight

    readonly property var clockLocale: Qt.locale("es_MX")

    // Qt sólo interpreta "h" como hora de 12 h cuando va junto a "AP"; a
    // solas devuelve 24 h. Calculamos la hora 12 h a mano.
    readonly property int hour12: {
        const h = clock.date.getHours() % 12;
        return h === 0 ? 12 : h;
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // ── Formato y avisos ─────────────────────────────────────────────────

    function formatElapsed(seconds) {
        const s = Math.max(0, Math.floor(seconds));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return String(m).padStart(2, "0") + ":" + String(r).padStart(2, "0");
    }

    function showToast(text, path, icon, isError, sticky) {
        root.toastText = text;
        root.toastPath = path || "";
        root.toastIcon = icon || "";
        root.toastError = isError === true;
        if (sticky === true)
            toastTimer.stop();
        else
            toastTimer.restart();
    }

    function dismissToast() {
        toastTimer.stop();
        root.toastText = "";
        root.toastPath = "";
        root.toastIcon = "";
        root.toastError = false;
    }

    // ── Captura de pantalla ─────────────────────────────────────────────

    function takeScreenshot() {
        const mode = root.screenshotMode;
        root.optionsOpen = false;
        root.captureMode = false;
        root.pendingScreenshotMode = mode;
        if (root.screenshotDelay > 0) {
            root.countdown = root.screenshotDelay;
            root.showToast("Captura en " + root.countdown + "…", "", "camera", false);
            countdownTimer.restart();
        } else {
            root.triggerScreenshot(mode);
        }
    }

    function triggerScreenshot(mode) {
        screenshotProcess.command = ["caparazon-wm", "screenshot", mode];
        screenshotProcess.running = true;
    }

    // ── Grabación ────────────────────────────────────────────────────────

    function applyRecordPayload(payload) {
        if (!payload || typeof payload !== "object")
            return;
        if (payload.recording === false) {
            root.recording = false;
            root.recordingPaused = false;
            root.elapsedSeconds = 0;
            return;
        }
        if (payload.recording === true) {
            const wasRecording = root.recording;
            root.recording = true;
            root.recordingPaused = payload.paused === true;
            if (typeof payload.elapsed === "number") {
                root.elapsedSeconds = Math.max(0, Math.floor(payload.elapsed));
            } else if (!wasRecording && typeof payload.started === "number") {
                root.elapsedSeconds = Math.max(
                    0, Math.floor(Date.now() / 1000 - payload.started));
            }
            if (root.tipTarget === recordButton) {
                root.tipText = root.recording
                    ? "Detener grabación" : "Iniciar grabación";
            } else if (root.tipTarget === pauseButton) {
                root.tipText = root.recordingPaused
                    ? "Reanudar grabación" : "Pausar grabación";
            }
        }
    }

    // Interacción base. Va declarada antes que los iconos para quedar por
    // debajo de ellos: los clics de los iconos tienen prioridad.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPositionChanged: {
            if (root.captureMode)
                autoExit.restart();
        }
        onWheel: (wheel) => {
            root.captureMode = !root.captureMode;
            autoExit.restart();
            wheel.accepted = true;
        }
        onClicked: (mouse) => {
            if (root.captureMode) {
                // Clic izquierdo en el fondo del modo captura: volver al reloj.
                root.captureMode = false;
            } else if (root.showingToast) {
                root.dismissToast();
            } else {
                root.activated();
            }
        }
    }

    // Salida automática tras 10 s sin actividad en el modo captura.
    Timer {
        id: autoExit
        interval: 10000
        repeat: false
        running: root.captureMode
        onTriggered: root.captureMode = false
    }

    // ── Aviso efímero ────────────────────────────────────────────────────

    Timer {
        id: toastTimer
        interval: 4000
        repeat: false
        onTriggered: root.dismissToast()
    }

    Timer {
        id: countdownTimer
        interval: 1000
        repeat: true
        onTriggered: {
            root.countdown -= 1;
            if (root.countdown > 0) {
                root.showToast(
                    "Captura en " + root.countdown + "…", "", "camera", false);
            } else {
                countdownTimer.stop();
                root.triggerScreenshot(root.pendingScreenshotMode);
            }
        }
    }

    // ── Modo reloj (captureMode: false) ──────────────────────────────────

    Row {
        id: row
        visible: !root.vertical && opacity > 0
        opacity: (root.captureMode || root.showingToast) ? 0 : 1
        scale: (root.captureMode || root.showingToast) ? 0.94 : 1.0
        anchors.centerIn: parent
        spacing: 9

        Behavior on opacity {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }

        Behavior on scale {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }

        // Punto rojo discreto mientras se graba (aunque el menú esté cerrado).
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.recording
            width: 7
            height: 7
            radius: ShellLayout.retroRadius(3.5)
            color: Theme.m3Error

            SequentialAnimation on opacity {
                running: root.recording
                loops: Animation.Infinite
                NumberAnimation {
                    to: 0.35; duration: 550; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    to: 1.0; duration: 550; easing.type: Easing.InOutSine
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            color: Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 15
            font.weight: Font.DemiBold
            text: root.clockLocale.toString(clock.date, "h:mm AP")
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.compact
            width: 1
            height: 14
            color: Theme.hairline
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.compact
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 12
            text: root.clockLocale.toString(clock.date, "ddd d MMM")
        }
    }

    // Vertical: hora, minutos y AM/PM apilados en ese orden, siempre en 12 h.
    Column {
        id: column
        visible: root.vertical && opacity > 0
        // En burbuja el reloj se queda: la cápsula flota a su lado.
        opacity: ((root.captureMode && !root.capturePopupMode)
            || root.showingToast) ? 0 : 1
        scale: ((root.captureMode && !root.capturePopupMode)
            || root.showingToast) ? 0.94 : 1.0
        anchors.centerIn: parent
        spacing: 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }

        Behavior on scale {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.recording
            width: 6
            height: 6
            radius: ShellLayout.retroRadius(3)
            color: Theme.m3Error

            SequentialAnimation on opacity {
                running: root.recording
                loops: Animation.Infinite
                NumberAnimation {
                    to: 0.35; duration: 550; easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    to: 1.0; duration: 550; easing.type: Easing.InOutSine
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 13
            font.weight: Font.DemiBold
            // Dos dígitos siempre: la columna no cambia de ancho al pasar
            // de las 9 a las 10 y la hora se lee alineada.
            text: String(root.hour12).padStart(2, "0")
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 13
            font.weight: Font.DemiBold
            text: root.clockLocale.toString(clock.date, "mm")
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 9
            font.weight: Font.Medium
            text: root.clockLocale.toString(clock.date, "AP")
        }
    }

    // ── Modo captura (captureMode: true) ─────────────────────────────────
    // Cápsula igual a la de la bandeja: pastilla con el acento translúcido
    // de fondo, sin borde.

    Rectangle {
        id: capturePill
        // En la Barra dock vertical la cápsula se muda a la burbuja; en el
        // resto de posiciones sigue en su ranura, como siempre.
        parent: root.capturePopupMode ? capturePopupBody : root
        anchors.centerIn: parent
        opacity: root.captureMode ? 1 : 0
        scale: root.captureMode ? 1.0 : 0.92
        visible: opacity > 0

        implicitWidth: root.vertical ? 34 : captureContent.width + 12
        implicitHeight: root.vertical ? captureContent.height + 12 : 32
        width: implicitWidth
        height: implicitHeight
        radius: ShellLayout.retroRadius(Math.min(width, height) / 2)
        color: Qt.rgba(Theme.m3Primary.r, Theme.m3Primary.g,
            Theme.m3Primary.b, 0.16)

        Behavior on opacity {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }

        Behavior on scale {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }

        Item {
            id: captureContent

            anchors.centerIn: parent
            width: root.vertical
                ? Math.max(captureGrid.implicitWidth,
                    recordTimer.visible ? recordTimer.implicitWidth : 0)
                : captureGrid.implicitWidth
                    + (recordTimer.visible ? 8 + recordTimer.implicitWidth : 0)
            height: root.vertical
                ? captureGrid.implicitHeight
                    + (recordTimer.visible ? 4 + recordTimer.implicitHeight : 0)
                : Math.max(captureGrid.implicitHeight,
                    recordTimer.visible ? recordTimer.implicitHeight : 0)

            Grid {
                id: captureGrid
                x: root.vertical
                    ? Math.round((captureContent.width - implicitWidth) / 2) : 0
                y: root.vertical
                    ? 0
                    : Math.round((captureContent.height - implicitHeight) / 2)
                columns: root.vertical ? 1 : (root.recording ? 4 : 3)
                spacing: root.vertical ? 4 : 6

                // Icono de captura de pantalla (cámara)
                Rectangle {
                    id: captureButton
                    width: 28
                    height: 28
                    radius: ShellLayout.retroRadius(8)
                    color: "transparent"

                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 16
                        source: IconResolver.firstOf(["camera-photo", "camera"])
                        scale: captureMA.containsMouse ? 1.08 : 1.0
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: ShellLayout.barIconTint ? 1.0 : 0.0
                            colorizationColor: captureMA.containsMouse
                                ? Theme.iconTint : Theme.iconTintMuted
                        }

                        Behavior on scale {
                            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
                        }
                    }

                    MouseArea {
                        id: captureMA
                        anchors.fill: parent
                        enabled: root.captureMode
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            root.showTip(captureButton,
                                "Captura: " + root.screenshotModeLabel);
                            autoExit.restart();
                        }
                        onExited: root.hideTip(captureButton)
                        onPositionChanged: {
                            if (root.captureMode)
                                autoExit.restart();
                        }
                        onClicked: {
                            root.takeScreenshot();
                            autoExit.restart();
                        }
                    }
                }

                // Icono de grabación (videocámara)
                Rectangle {
                    id: recordButton
                    width: 28
                    height: 28
                    radius: ShellLayout.retroRadius(8)
                    color: "transparent"

                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 16
                        source: IconResolver.firstOf(["camera-video", "media-record", "record"])
                        scale: recordMA.containsMouse ? 1.08 : 1.0
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: ShellLayout.barIconTint ? 1.0 : 0.0
                            colorizationColor: root.recording
                                ? Theme.m3Error
                                : (recordMA.containsMouse
                                    ? Theme.iconTint : Theme.iconTintMuted)
                        }

                        Behavior on scale {
                            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
                        }
                    }

                    // Punto rojo parpadeante cuando está grabando
                    Rectangle {
                        visible: root.recording && !root.recordingPaused
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.rightMargin: 3
                        anchors.topMargin: 3
                        width: 7
                        height: 7
                        radius: ShellLayout.retroRadius(3.5)
                        color: Theme.m3Error

                        SequentialAnimation on opacity {
                            running: root.recording && !root.recordingPaused
                            loops: Animation.Infinite
                            NumberAnimation {
                                to: 0.35; duration: 550; easing.type: Easing.InOutSine
                            }
                            NumberAnimation {
                                to: 1.0; duration: 550; easing.type: Easing.InOutSine
                            }
                        }
                    }

                    MouseArea {
                        id: recordMA
                        anchors.fill: parent
                        enabled: root.captureMode
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            root.showTip(recordButton, root.recording
                                ? "Detener grabación" : "Iniciar grabación");
                            autoExit.restart();
                        }
                        onExited: root.hideTip(recordButton)
                        onPositionChanged: {
                            if (root.captureMode)
                                autoExit.restart();
                        }
                        onClicked: {
                            root.optionsOpen = false;
                            root.recordCommand = [
                                "caparazon-wm", "record",
                                root.recording ? "stop" : "start"
                            ];
                            recordProcess.running = true;
                            autoExit.restart();
                        }
                    }
                }

                // Icono de pausa / reanudar (solo mientras se graba)
                Rectangle {
                    id: pauseButton
                    visible: root.recording
                    width: 28
                    height: 28
                    radius: ShellLayout.retroRadius(8)
                    color: "transparent"

                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 16
                        source: root.recordingPaused
                            ? IconResolver.firstOf(["media-playback-start"])
                            : IconResolver.firstOf(["media-playback-pause", "media-playback-paused"])
                        scale: pauseMA.containsMouse ? 1.08 : 1.0
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: ShellLayout.barIconTint ? 1.0 : 0.0
                            colorizationColor: pauseMA.containsMouse
                                ? Theme.iconTint : Theme.iconTintMuted
                        }

                        Behavior on scale {
                            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
                        }
                    }

                    MouseArea {
                        id: pauseMA
                        anchors.fill: parent
                        enabled: root.captureMode && root.recording
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            root.showTip(pauseButton, root.recordingPaused
                                ? "Reanudar grabación" : "Pausar grabación");
                            autoExit.restart();
                        }
                        onExited: root.hideTip(pauseButton)
                        onPositionChanged: {
                            if (root.captureMode)
                                autoExit.restart();
                        }
                        onClicked: {
                            root.optionsOpen = false;
                            root.recordCommand = [
                                "caparazon-wm", "record",
                                root.recordingPaused ? "resume" : "pause"
                            ];
                            recordProcess.running = true;
                            autoExit.restart();
                        }
                    }
                }

                // Icono de opciones de captura (modo y retardo)
                Rectangle {
                    id: optionsButton
                    width: 28
                    height: 28
                    radius: ShellLayout.retroRadius(8)
                    color: "transparent"

                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 16
                        source: IconResolver.firstOf([
                            "preferences-system", "preferences-system-symbolic",
                            "emblem-system"])
                        scale: optionsMA.containsMouse ? 1.08 : 1.0
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: ShellLayout.barIconTint ? 1.0 : 0.0
                            colorizationColor: root.optionsOpen
                                ? Theme.m3Primary
                                : (optionsMA.containsMouse
                                    ? Theme.iconTint : Theme.iconTintMuted)
                        }

                        Behavior on scale {
                            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
                        }
                    }

                    MouseArea {
                        id: optionsMA
                        anchors.fill: parent
                        enabled: root.captureMode
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            root.showTip(optionsButton, "Opciones de captura");
                            autoExit.restart();
                        }
                        onExited: root.hideTip(optionsButton)
                        onPositionChanged: {
                            if (root.captureMode)
                                autoExit.restart();
                        }
                        onClicked: {
                            root.optionsOpen = !root.optionsOpen;
                            tipDelay.stop();
                            root.tipVisible = false;
                            autoExit.restart();
                        }
                    }
                }
            }

            // Cronómetro de grabación (mm:ss) o aviso de pausa.
            Text {
                id: recordTimer
                visible: root.recording
                x: root.vertical
                    ? Math.round((captureContent.width - implicitWidth) / 2)
                    : captureGrid.x + captureGrid.implicitWidth + 8
                y: root.vertical
                    ? captureGrid.y + captureGrid.implicitHeight + 4
                    : Math.round((captureContent.height - implicitHeight) / 2)
                text: root.recordingPaused
                    ? "PAUSA " + root.formatElapsed(root.elapsedSeconds)
                    : root.formatElapsed(root.elapsedSeconds)
                color: root.recordingPaused ? Theme.textDim : Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 11
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
            }
        }
    }

    // Burbuja del modo captura en la Barra dock vertical: misma gramática
    // que la bandeja —cristal anclado al reloj, 8 px de aire contra la
    // barra y creciendo hacia el interior— para que la cápsula no se
    // encime sobre los elementos vecinos de la columna.
    PopupWindow {
        id: capturePopup

        readonly property int bleed: 12
        readonly property int barGap: 6
        readonly property int anchorInset: Math.max(0, bleed - barGap)
        readonly property int anchorSideOffset:
            Math.round((Theme.barHeight - root.width) / 2) + barGap - bleed

        visible: root.captureMode && root.capturePopupMode
        color: "transparent"
        grabFocus: false

        anchor.item: root
        anchor.edges: root.barAtLeft
            ? (Edges.Left | Edges.Top)
            : (Edges.Right | Edges.Top)
        anchor.gravity: root.barAtLeft
            ? (Edges.Right | Edges.Bottom)
            : (Edges.Left | Edges.Bottom)
        anchor.adjustment: PopupAdjustment.SlideY
        anchor.rect.x: (root.barAtLeft
            ? root.width + capturePopup.anchorSideOffset
            : -capturePopup.anchorSideOffset)
            - ShellLayout.popupAnchorOffsetX(capturePopup.screen)
        anchor.rect.y: -capturePopup.anchorInset
            - ShellLayout.popupAnchorOffsetY(capturePopup.screen)
        anchor.rect.width: 1
        anchor.rect.height: 1

        implicitWidth: capturePopupBody.width + bleed * 2
        implicitHeight: capturePopupBody.height + bleed * 2
        mask: Region { item: capturePopupBody }

        Shortcut {
            sequence: "Escape"
            enabled: root.captureMode && root.capturePopupMode
            onActivated: root.captureMode = false
        }

        Item {
            anchors.fill: parent
            opacity: root.captureMode ? 1 : 0
            Behavior on opacity {
                NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
            }

            Item {
                id: capturePopupBody
                x: capturePopup.bleed
                y: capturePopup.bleed
                width: capturePill.implicitWidth + 12
                height: capturePill.implicitHeight + 12

                MultiEffect {
                    source: captureBubble
                    anchors.fill: captureBubble
                    blurMax: 24
                    shadowEnabled: true
                    shadowColor: Theme.shadowColor
                    shadowOpacity: 0.20
                    shadowBlur: 0.32
                    shadowHorizontalOffset: root.barAtLeft ? 3 : -3
                    shadowVerticalOffset: 0
                }

                Rectangle {
                    id: captureBubble
                    anchors.fill: parent
                    color: "transparent"

                    GlassCard {
                        anchors.fill: parent
                        radius: ShellLayout.retroRadius(16)
                        fill: Theme.surface
                    }
                }

                // Con el puntero dentro de la burbuja no hay cuenta atrás:
                // dejar el ratón sobre un icono no debe cerrar el menú ni
                // hacerlo parpadear. Al salir, vuelve la gracia de 10 s.
                HoverHandler {
                    onHoveredChanged: {
                        if (hovered)
                            autoExit.stop();
                        else if (root.captureMode)
                            autoExit.restart();
                    }
                }
            }
        }
    }

    // ── Aviso efímero con acción ─────────────────────────────────────────

    Rectangle {
        id: toastPill
        anchors.centerIn: parent
        opacity: root.showingToast ? 1 : 0
        scale: root.showingToast ? 1.0 : 0.92
        visible: opacity > 0

        implicitWidth: root.vertical
            ? 26
            : Math.min(300, toastRow.implicitWidth + 16)
        implicitHeight: root.vertical ? 26 : 28
        width: implicitWidth
        height: implicitHeight
        radius: ShellLayout.retroRadius(9)
        color: "transparent"

        Behavior on opacity {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }

        Behavior on scale {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }

        GlassCard {
            anchors.fill: parent
            radius: toastPill.radius
            fill: Theme.chip
            bevel: 6
        }

        Row {
            id: toastRow
            anchors.centerIn: parent
            spacing: 7

            IconImage {
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 15
                source: {
                    if (root.toastIcon === "camera")
                        return IconResolver.firstOf(["camera-photo", "camera"]);
                    if (root.toastIcon === "video")
                        return IconResolver.firstOf(["camera-video", "media-record", "record"]);
                    if (root.toastIcon === "error")
                        return IconResolver.firstOf(["dialog-error", "dialog-warning"]);
                    return "";
                }
                visible: source !== ""
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: ShellLayout.barIconTint ? 1.0 : 0.0
                    colorizationColor: root.toastError
                        ? Theme.m3Error : Theme.iconTint
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.vertical
                text: root.toastText
                color: root.toastError ? Theme.m3Error : Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 11
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                maximumLineCount: 1
                width: Math.min(260, implicitWidth)
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.showingToast
            cursorShape: root.toastPath !== ""
                ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                if (root.toastPath !== "") {
                    openProcess.command = ["caparazon-wm", "open", root.toastPath];
                    openProcess.running = true;
                }
                root.dismissToast();
            }
        }
    }

    // ── Menú de opciones de captura (modo y retardo) ─────────────────────

    Loader {
        active: root.optionsOpen && root.captureMode
        sourceComponent: PopupWindow {
            id: optionsPopup
            visible: true
            color: "transparent"
            grabFocus: false

            readonly property int bleed: 14
            readonly property int bodyWidth: 236

            anchor.item: optionsButton
            anchor.edges: root.vertical
                ? (root.barAtLeft ? Edges.Right : Edges.Left)
                : (root.tipAbove ? Edges.Bottom : Edges.Top)
            anchor.gravity: root.vertical
                ? (root.barAtLeft ? Edges.Right : Edges.Left)
                : (root.tipAbove ? Edges.Top : Edges.Bottom)
            anchor.adjustment: root.vertical
                ? PopupAdjustment.SlideY : PopupAdjustment.SlideX
            anchor.rect.x: (root.capturePopupMode
                ? (root.barAtLeft
                    ? optionsButton.width + 9 + 6 - optionsPopup.bleed
                    : -(9 + 6 - optionsPopup.bleed))
                : root.vertical
                    ? (root.barAtLeft
                        ? Math.round((Theme.barHeight + optionsButton.width) / 2 + 6)
                        : -Math.round((Theme.barHeight - optionsButton.width) / 2 + 6))
                    : Math.round(optionsButton.width / 2))
                - ShellLayout.popupAnchorOffsetX(optionsPopup.screen)
            // Mismo aire visible que bandeja y anillos: 6 px desde el
            // borde real de la barra, descontando el bleed de sombra.
            anchor.rect.y: (root.vertical
                ? Math.round(optionsButton.height / 2)
                : (root.tipAbove
                    ? -(root.barThickness - optionsButton.height) / 2 - 6
                        + optionsPopup.bleed
                    : Math.round((root.barThickness + optionsButton.height) / 2
                        + 6 - optionsPopup.bleed)))
                - ShellLayout.popupAnchorOffsetY(optionsPopup.screen)
            anchor.rect.width: 1
            anchor.rect.height: 1

            implicitWidth: bodyWidth + bleed * 2
            implicitHeight: optionsBody.height + bleed * 2

            mask: Region { item: optionsBody }

            Item {
                id: optionsBody
                x: optionsPopup.bleed
                y: optionsPopup.bleed
                width: optionsPopup.bodyWidth
                height: optionsColumn.implicitHeight + 24

                // Sombra hacia dentro de la pantalla: en Liquid Glass no
                // hay sombra exterior; el Loader ni instancia el efecto,
                // como la elevación de la barra.
                Loader {
                    active: !Theme.liquidGlass && !Theme.comic
                    anchors.fill: optionsBubble
                    sourceComponent: Component {
                        MultiEffect {
                            anchors.fill: parent
                            source: optionsBubble
                            blurMax: 24
                            shadowEnabled: true
                            shadowColor: Theme.shadowColor
                            shadowOpacity: 0.20
                            shadowBlur: 0.32
                            shadowHorizontalOffset: root.vertical
                                ? (root.barAtLeft ? 3 : -3)
                                : 0
                            shadowVerticalOffset: root.vertical
                                ? 0 : (root.tipAbove ? -3 : 3)
                        }
                    }
                }

                Rectangle {
                    id: optionsBubble
                    anchors.fill: parent
                    color: "transparent"

                    GlassCard {
                        anchors.fill: parent
                        radius: ShellLayout.retroRadius(16)
                        fill: Theme.surface
                    }
                }

                Column {
                    id: optionsColumn
                    x: 12
                    y: 12
                    width: parent.width - 24
                    spacing: 8

                    Text {
                        text: "Modo de captura"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                    }

                    Row {
                        id: modeRow
                        width: parent.width
                        spacing: 4

                        Repeater {
                            model: root.screenshotModes

                            delegate: Rectangle {
                                id: modeSegment
                                required property var modelData
                                readonly property bool current:
                                    modelData.key === root.screenshotMode

                                width: (modeRow.width - 8) / 3
                                height: 30
                                radius: ShellLayout.retroRadius(10)
                                color: current ? Theme.m3Primary : Theme.chip

                                Behavior on color {
                                    ColorAnimation { duration: Theme.durFast }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: modeSegment.modelData.label
                                    color: modeSegment.current
                                        ? Theme.m3OnPrimary : Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.screenshotMode =
                                            modeSegment.modelData.key;
                                        autoExit.restart();
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        text: "Retardo"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                    }

                    Row {
                        id: delayRow
                        width: parent.width
                        spacing: 4

                        Repeater {
                            model: root.screenshotDelays

                            delegate: Rectangle {
                                id: delaySegment
                                required property var modelData
                                readonly property bool current:
                                    modelData.key === root.screenshotDelay

                                width: (delayRow.width - 8) / 3
                                height: 30
                                radius: ShellLayout.retroRadius(10)
                                color: current ? Theme.m3Primary : Theme.chip

                                Behavior on color {
                                    ColorAnimation { duration: Theme.durFast }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: delaySegment.modelData.label
                                    color: delaySegment.current
                                        ? Theme.m3OnPrimary : Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.screenshotDelay =
                                            Number(delaySegment.modelData.key);
                                        autoExit.restart();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Globo de ayuda ───────────────────────────────────────────────────

    // Retardo generoso: el globo es una ayudita para quien no conoce los
    // botones; a quien ya los conoce no debe molestarle al pasar el ratón.
    Timer {
        id: tipDelay
        interval: 1200
        repeat: false
        onTriggered: root.tipVisible = true
    }

    function showTip(target, text) {
        root.tipTarget = target;
        root.tipText = text;
        // Si el globo ya estaba a la vista (pasar de un icono a otro), se
        // queda y sólo cambia el texto: apagarlo y reabrirlo tras el
        // retardo se leía como un parpadeo.
        if (root.tipVisible) {
            tipDelay.stop();
            return;
        }
        root.tipVisible = false;
        tipDelay.restart();
    }

    function hideTip(target) {
        if (root.tipTarget === target) {
            tipDelay.stop();
            root.tipVisible = false;
            root.tipTarget = null;
        }
    }

    Loader {
        active: root.tipVisible && root.tipText !== "" && root.tipTarget !== null
        sourceComponent: PopupWindow {
            id: tip
            visible: true
            color: "transparent"
            grabFocus: false

            readonly property int bleed: 14
            readonly property int bodyWidth: Math.max(96, tipText.implicitWidth + 28)
            readonly property int bodyHeight: 36

            anchor.item: root.tipTarget
            anchor.edges: root.vertical
                ? (root.barAtLeft ? Edges.Right : Edges.Left)
                : (root.tipAbove ? Edges.Bottom : Edges.Top)
            anchor.gravity: root.vertical
                ? (root.barAtLeft ? Edges.Right : Edges.Left)
                : (root.tipAbove ? Edges.Top : Edges.Bottom)
            anchor.adjustment: root.vertical
                ? PopupAdjustment.SlideY : PopupAdjustment.SlideX
            anchor.rect.x: (root.capturePopupMode
                ? (root.barAtLeft
                    ? root.tipTarget.width + 9 + 6 - tip.bleed
                    : -(9 + 6 - tip.bleed))
                : root.vertical
                    ? (root.barAtLeft
                        ? Math.round((Theme.barHeight + root.tipTarget.width) / 2 + 6)
                        : -Math.round((Theme.barHeight - root.tipTarget.width) / 2 + 6))
                    : Math.round(root.tipTarget.width / 2))
                - ShellLayout.popupAnchorOffsetX(tip.screen)
            // Mismo aire visible que bandeja y anillos: 6 px desde el
            // borde real de la barra, descontando el bleed de sombra.
            anchor.rect.y: (root.vertical
                ? Math.round(root.tipTarget.height / 2)
                : (root.tipAbove
                    ? -(root.barThickness - root.tipTarget.height) / 2 - 6
                        + tip.bleed
                    : Math.round((root.barThickness + root.tipTarget.height) / 2
                        + 6 - tip.bleed)))
                - ShellLayout.popupAnchorOffsetY(tip.screen)
            anchor.rect.width: 1
            anchor.rect.height: 1

            implicitWidth: bodyWidth + bleed * 2
            implicitHeight: bodyHeight + bleed * 2

            mask: Region { item: bubble }

            Item {
                id: body
                x: tip.bleed
                y: tip.bleed
                width: tip.bodyWidth
                height: tip.bodyHeight

                // Sombra hacia dentro de la pantalla: en Liquid Glass no
                // hay sombra exterior; el Loader ni instancia el efecto,
                // como la elevación de la barra.
                Loader {
                    active: !Theme.liquidGlass && !Theme.comic
                    anchors.fill: bubble
                    sourceComponent: Component {
                        MultiEffect {
                            anchors.fill: parent
                            source: bubble
                            blurMax: 24
                            shadowEnabled: true
                            shadowColor: Theme.shadowColor
                            shadowOpacity: 0.20
                            shadowBlur: 0.32
                            shadowHorizontalOffset: root.vertical
                                ? (root.barAtLeft ? 3 : -3)
                                : 0
                            shadowVerticalOffset: root.vertical
                                ? 0 : (root.tipAbove ? -3 : 3)
                        }
                    }
                }

                // Globo: el cristal va de fondo (GlassCard — en Liquid
                // Glass pinta el efecto igual que el resto de la shell; en
                // las demás paletas, el relleno plano de siempre) y el
                // texto va como hermano encima: dentro de la tarjeta el
                // shader del cristal sustituiría su capa completa.
                GlassCard {
                    id: bubble
                    anchors.fill: parent
                    radius: ShellLayout.retroRadius(16)
                    fill: Theme.surface
                    bevel: 5
                    comicOutline: 3
                    comicStrong: true
                }

                Text {
                    id: tipText
                    anchors.centerIn: parent
                    text: root.tipText
                    color: Theme.m3OnSurface
                    font.family: Theme.fontUI
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    wrapMode: Text.NoWrap
                    elide: Text.ElideNone
                    textFormat: Text.PlainText
                }
            }
        }
    }

    // ── Procesos ─────────────────────────────────────────────────────────

    Process {
        id: screenshotProcess
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                if (raw.length === 0)
                    return;
                try {
                    const payload = JSON.parse(raw);
                    const path = String(payload.path || "");
                    root.showToast("Captura guardada", path, "camera", false);
                } catch (e) {
                    root.showToast(
                        "No se pudo guardar la captura", "", "error", true);
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message.length > 0)
                    root.showToast("No se pudo capturar", "", "error", true);
            }
        }
    }

    Process {
        id: openProcess
    }

    Process {
        id: recordProcess
        command: root.recordCommand
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                if (raw.length === 0)
                    return;
                try {
                    const payload = JSON.parse(raw);
                    root.applyRecordPayload(payload);
                    if (payload.recording === false) {
                        const path = String(payload.path || "");
                        if (path.length > 0)
                            root.showToast("Grabación guardada", path, "video", false);
                        root.captureMode = false;
                    }
                } catch (e) {
                    // Respuesta inesperada: se ignora.
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message.length > 0)
                    root.showToast(
                        "No se pudo cambiar la grabación", "", "error", true);
            }
        }
    }

    Process {
        id: recordStatus
        command: ["caparazon-wm", "record", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                if (raw.length === 0)
                    return;
                try {
                    const payload = JSON.parse(raw);
                    root.applyRecordPayload(payload);
                } catch (e) {
                    root.applyRecordPayload({ recording: false });
                }
            }
        }
    }

    // El estado de grabación se consulta siempre: así el punto rojo del
    // reloj aparece aunque la grabación se inicie desde Configs rápidas.
    Timer {
        id: recordPoll
        interval: 2000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            if (!recordStatus.running)
                recordStatus.running = true;
        }
    }

    // Cronómetro local: avanza cada segundo entre consultas al CLI.
    Timer {
        interval: 1000
        repeat: true
        running: root.recording && !root.recordingPaused
        onTriggered: root.elapsedSeconds += 1
    }

    onCaptureModeChanged: {
        if (captureMode) {
            if (!recordStatus.running)
                recordStatus.running = true;
            autoExit.restart();
        } else {
            root.optionsOpen = false;
            tipDelay.stop();
            root.tipVisible = false;
            root.tipTarget = null;
        }
    }
}

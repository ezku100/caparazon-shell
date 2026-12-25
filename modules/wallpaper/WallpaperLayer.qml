import Quickshell
import Quickshell.Wayland
import QtMultimedia
import QtQuick
import "../../theme"
import "WallpaperLogic.js" as WallpaperLogic

/*
  Capa del fondo propio de Caparazón Shell: imágenes, GIF y vídeo con dos
  capas y transiciones solapadas ("fade", "zoom" y "slide"). En Plasma usa
  WlrLayer.Bottom y deja debajo el plugin org.caparazon.shell.wallpaper como
  respaldo fijo; en niri usa WlrLayer.Background.
*/
PanelWindow {
    id: root

    required property var modelData

    // Ruta pedida ya normalizada: si current sólo tiene espacios, la capa no
    // se mapea (evita una superficie transparente/negra sin contenido).
    readonly property string requestedSource: {
        const value = WallpaperSettings.current;
        return value === undefined || value === null
            ? "" : String(value).trim();
    }
    visible: WallpaperSettings.enabled && root.requestedSource !== ""
    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    // En Plasma deja ver la imagen fija de respaldo del plugin mientras
    // carga el motor QML; en niri usa el fondo del tema.
    color: WallpaperSettings.plasmaSession ? "transparent" : Theme.m3Background
    exclusiveZone: -2
    focusable: false
    // En KDE, WlrLayer.Background comparte pila con la ventana del
    // escritorio de Plasma y puede quedar tapada al recargar el wallpaper;
    // Bottom queda por encima del escritorio y por debajo de las ventanas.
    WlrLayershell.layer: WallpaperSettings.plasmaSession
        ? WlrLayer.Bottom : WlrLayer.Background
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // KWin mapea namespaces desconocidos a WindowType::Normal y la superficie
    // puede colapsar en la esquina del Overview; "utility" es un scope
    // reconocido y excluido del WindowHeap (máscara 0), sin ser Notification
    // (KWin 6.7 lo deslizaría con slidingnotifications al mapear); se evita
    // "desktop" por KWin 525792. No cambia capa, anclas ni máscara.
    WlrLayershell.namespace: "utility"

    // Toda la superficie es transparente al puntero.
    mask: Region {
        x: 0
        y: 0
        width: 0
        height: 0
    }

    readonly property bool playbackEnabled: root.visible
        && WallpaperSettings.enabled
        && root.requestedSource !== ""

    // Mientras la capa entrante carga un medio animado, se congela la frontal
    // también animada en esa misma pantalla: nunca se decodifican dos
    // vídeos/GIF a la vez aquí. Las demás pantallas siguen animando igual.
    readonly property bool frontHeldForLoad: WallpaperLogic.shouldHoldFront(
        root.phase,
        root.frontLayer().kind,
        root.backLayer().kind)

    onFrontHeldForLoadChanged: root.updatePlayback()

    function mediaKind(kind) {
        return kind === "video";
    }

    // "idle", "loading" (capa trasera cargando), "settling" (espera de
    // asentamiento) o "transitioning" (capa nueva entrando sobre la vieja).
    property string phase: "idle"
    property int front: 0
    property string shownSource: ""
    property string incomingSource: ""
    property string stagedSource: ""
    property string pendingTarget: ""
    property int swapToken: 0
    property int swapDuration: 700
    property int incomingScaleEasing: Easing.OutQuart
    // Índice de la capa vieja que se mantiene debajo hasta que la nueva
    // pinte de verdad (GIF grandes tardan más que el timeout de seguridad).
    property int cleanupIndex: -1

    function frontLayer() {
        return root.front === 0 ? layerA : layerB;
    }

    function backLayer() {
        return root.front === 0 ? layerB : layerA;
    }

    function resetLayer(layer, index) {
        if (index === 0) {
            videoA.pause();
            videoA.stop();
        } else {
            videoB.pause();
            videoB.stop();
        }
        layer.source = "";
        layer.kind = "";
        layer.layerActive = false;
        layer.preloading = false;
        layer.ready = false;
        layer.failed = false;
        layer.kbActive = false;
        layer.opacity = 0;
        layer.scale = 1;
        layer.slideOffset = 0;
        layer.z = 0;
    }

    function layerPlaybackAllowed(index) {
        const layer = index === 0 ? layerA : layerB;
        return WallpaperLogic.shouldPlayLayer({
            playbackEnabled: root.playbackEnabled,
            kind: layer.kind,
            source: layer.source,
            layerActive: layer.layerActive,
            preloading: layer.preloading,
            frontHeldForLoad: root.frontHeldForLoad,
            isFront: index === root.front
        });
    }

    function layerShouldAnimate(index) {
        const layer = index === 0 ? layerA : layerB;
        return layer.kind === "animated" && root.layerPlaybackAllowed(index);
    }

    function shouldPlayVideo(index) {
        const layer = index === 0 ? layerA : layerB;
        return root.mediaKind(layer.kind) && root.layerPlaybackAllowed(index);
    }

    // No se llama play() hasta que el backend ha cargado el medio: pedir
    // reproducción antes de salir de NoMedia/Loading deja VideoOutput vacío o
    // invisible en algunas versiones de QtMultimedia.
    function videoCanPlay(player) {
        return player.source !== ""
            && player.error === MediaPlayer.NoError
            && player.mediaStatus !== MediaPlayer.NoMedia
            && player.mediaStatus !== MediaPlayer.LoadingMedia
            && player.mediaStatus !== MediaPlayer.InvalidMedia;
    }

    function updatePlayback() {
        if (root.shouldPlayVideo(0) && root.videoCanPlay(videoA)) {
            if (videoA.playbackState !== MediaPlayer.PlayingState)
                videoA.play();
        } else if (videoA.playbackState === MediaPlayer.PlayingState) {
            videoA.pause();
        }
        if (root.shouldPlayVideo(1) && root.videoCanPlay(videoB)) {
            if (videoB.playbackState !== MediaPlayer.PlayingState)
                videoB.play();
        } else if (videoB.playbackState === MediaPlayer.PlayingState) {
            videoB.pause();
        }
    }

    function updateKenBurns() {
        const enabled = WallpaperSettings.kenBurns && root.playbackEnabled;
        layerA.kbActive = enabled && layerA.kind === "image"
            && layerA.layerActive && layerA.source !== "";
        layerB.kbActive = enabled && layerB.kind === "image"
            && layerB.layerActive && layerB.source !== "";
    }

    function rendererReady(index) {
        if (index === 0) {
            if (layerA.kind === "image")
                return imageA.status === Image.Ready;
            if (layerA.kind === "animated")
                return animatedA.status === AnimatedImage.Ready;
            if (root.mediaKind(layerA.kind))
                return videoA.hasVideo
                    || videoA.playbackState === MediaPlayer.PlayingState;
            return false;
        }
        if (layerB.kind === "image")
            return imageB.status === Image.Ready;
        if (layerB.kind === "animated")
            return animatedB.status === AnimatedImage.Ready;
        if (root.mediaKind(layerB.kind))
            return videoB.hasVideo
                || videoB.playbackState === MediaPlayer.PlayingState;
        return false;
    }

    function rendererFailed(index) {
        if (index === 0) {
            if (layerA.kind === "image")
                return imageA.status === Image.Error;
            if (layerA.kind === "animated")
                return animatedA.status === AnimatedImage.Error;
            if (root.mediaKind(layerA.kind))
                return videoA.error !== MediaPlayer.NoError
                    || videoA.mediaStatus === MediaPlayer.InvalidMedia;
            return false;
        }
        if (layerB.kind === "image")
            return imageB.status === Image.Error;
        if (layerB.kind === "animated")
            return animatedB.status === AnimatedImage.Error;
        if (root.mediaKind(layerB.kind))
            return videoB.error !== MediaPlayer.NoError
                || videoB.mediaStatus === MediaPlayer.InvalidMedia;
        return false;
    }

    function checkLayerReady(index) {
        const layer = index === 0 ? layerA : layerB;
        if (layer.source === "")
            return;
        // Primera carga directa (sin transición).
        if (root.phase === "idle" && index === root.front
                && layer.source === root.shownSource) {
            if (root.rendererReady(index)) {
                if (!layer.ready)
                    layer.ready = true;
            } else if (root.rendererFailed(index) && !layer.failed) {
                layer.failed = true;
                layer.ready = true;
            }
            return;
        }
        if (root.phase !== "loading" || index !== 1 - root.front)
            return;
        if (layer.source !== root.stagedSource)
            return;
        if (root.rendererReady(index))
            root.layerReady(index);
        else if (root.rendererFailed(index))
            root.layerFailed(index);
    }

    function layerReady(index) {
        if (index !== 1 - root.front)
            return;
        const layer = index === 0 ? layerA : layerB;
        if (layer.source === "" || layer.source !== root.stagedSource)
            return;
        if (root.phase !== "loading" && root.phase !== "settling")
            return;
        if (layer.ready)
            return;
        layer.ready = true;
        safetyTimer.stop();
        root.phase = "settling";
        settleTimer.restart();
    }

    function layerFailed(index) {
        if (root.phase !== "loading" || index !== 1 - root.front)
            return;
        const layer = index === 0 ? layerA : layerB;
        if (layer.source === "" || layer.source !== root.stagedSource)
            return;
        layer.failed = true;
        // Un archivo corrupto no bloquea la capa: se ve el color de fondo del
        // tema y el usuario puede elegir otro fondo sin reiniciar la shell.
        root.layerReady(index);
    }

    function loadInitial(target) {
        safetyTimer.stop();
        settleTimer.stop();
        swapAnimation.stop();
        swapWatchdog.stop();
        root.swapToken++;
        root.cleanupIndex = -1;
        root.pendingTarget = "";
        root.incomingSource = "";
        root.stagedSource = "";
        root.front = 0;
        root.resetLayer(layerA, 0);
        root.resetLayer(layerB, 1);
        layerA.kind = WallpaperLogic.kindFor(target);
        layerA.layerActive = true;
        layerA.preloading = false;
        layerA.ready = false;
        layerA.failed = false;
        layerA.opacity = 1;
        layerA.scale = 1;
        layerA.slideOffset = 0;
        layerA.z = 0;
        layerB.z = 0;
        layerA.source = target;
        root.shownSource = target;
        root.phase = "idle";
        root.updatePlayback();
        root.updateKenBurns();
    }

    function startLoading(target) {
        root.restoreHeldLayer();
        const backIndex = 1 - root.front;
        const layer = backIndex === 0 ? layerA : layerB;
        const currentFront = backIndex === 0 ? layerB : layerA;
        safetyTimer.stop();
        settleTimer.stop();
        swapAnimation.stop();
        swapWatchdog.stop();
        root.swapToken++;
        const token = root.swapToken;
        root.cleanupIndex = -1;
        root.resetLayer(layer, backIndex);
        currentFront.layerActive = true;
        currentFront.preloading = false;
        currentFront.opacity = 1;
        currentFront.scale = 1;
        currentFront.slideOffset = 0;
        currentFront.z = 0;
        layer.kind = WallpaperLogic.kindFor(target);
        layer.ready = false;
        layer.failed = false;
        layer.layerActive = false;
        layer.preloading = true;
        layer.z = 1;
        const spec = WallpaperLogic.transitionSpec(
            WallpaperSettings.transition, 0.97, 1.0);
        layer.opacity = spec.incoming.opacityFrom;
        layer.scale = spec.incoming.scaleFrom;
        layer.slideOffset = spec.incoming.offsetFrom;
        root.stagedSource = target;
        root.incomingSource = target;
        root.pendingTarget = "";
        root.phase = "loading";
        layer.source = target;
        root.updatePlayback();
        root.updateKenBurns();
        safetyTimer.restart();
        Qt.callLater(function() {
            if (root.swapToken === token)
                root.checkLayerReady(backIndex);
        });
    }

    function cancelLoading() {
        safetyTimer.stop();
        settleTimer.stop();
        const backIndex = 1 - root.front;
        const layer = backIndex === 0 ? layerA : layerB;
        root.cleanupIndex = -1;
        root.resetLayer(layer, backIndex);
        root.phase = "idle";
        root.stagedSource = "";
        root.incomingSource = "";
        root.pendingTarget = "";
        root.updatePlayback();
        root.updateKenBurns();
    }

    function onSafetyTimeout(token) {
        if (token !== root.swapToken || root.phase !== "loading")
            return;
        const index = 1 - root.front;
        const layer = index === 0 ? layerA : layerB;
        if (layer.source === "" || layer.source !== root.stagedSource)
            return;
        if (root.rendererReady(index)) {
            root.layerReady(index);
            return;
        }
        if (root.rendererFailed(index)) {
            root.layerFailed(index);
            return;
        }
        // Sin fotograma todavía (GIF/vídeo 4K grande): no se enseña una capa
        // vacía ni negra; se rearma la espera con la frontal aún visible.
        safetyTimer.restart();
    }

    function beginTransition() {
        if (root.phase !== "settling" && root.phase !== "loading")
            return;
        const oldIndex = root.front;
        const newIndex = 1 - oldIndex;
        const oldLayer = oldIndex === 0 ? layerA : layerB;
        const newLayer = newIndex === 0 ? layerA : layerB;
        // No se anima una capa sin contenido: se vuelve a esperar con la
        // frontal intacta en lugar de enseñar un fotograma vacío/negro.
        if (!root.rendererReady(newIndex) && !root.rendererFailed(newIndex)
                && !newLayer.failed) {
            settleTimer.stop();
            safetyTimer.stop();
            root.phase = "loading";
            safetyTimer.restart();
            return;
        }
        settleTimer.stop();
        safetyTimer.stop();
        swapWatchdog.stop();
        root.swapToken++;
        root.phase = "transitioning";
        // La vieja se congela (sigue opaca debajo) durante el cruce para no
        // decodificar dos vídeos/GIF a la vez y evitar tirones.
        oldLayer.layerActive = false;
        oldLayer.preloading = false;
        newLayer.layerActive = true;
        newLayer.preloading = false;

        // La capa nueva entra encima con opacidad 0 sobre la vieja, que sigue
        // opaca debajo: nunca se ve el color de fondo entre wallpapers.
        oldLayer.z = 0;
        newLayer.z = 1;
        oldLayer.opacity = 1;
        oldLayer.scale = 1;
        oldLayer.slideOffset = 0;

        const spec = WallpaperLogic.transitionSpec(
            WallpaperSettings.transition, 0.97, 1.0);
        root.swapDuration = WallpaperLogic.transitionPhaseDuration(
            WallpaperSettings.transitionMs, 700);
        newLayer.opacity = spec.incoming.opacityFrom;
        newLayer.scale = spec.incoming.scaleFrom;
        newLayer.slideOffset = spec.incoming.offsetFrom;

        animNewOpacity.target = newLayer;
        animNewOpacity.from = spec.incoming.opacityFrom;
        animNewOpacity.to = spec.incoming.opacityTo;
        animNewScale.target = newLayer;
        animNewScale.from = spec.incoming.scaleFrom;
        animNewScale.to = spec.incoming.scaleTo;
        animNewOffset.target = newLayer;
        animNewOffset.from = spec.incoming.offsetFrom;
        animNewOffset.to = spec.incoming.offsetTo;
        root.incomingScaleEasing = spec.curves.incoming.scale === "OutBack"
            ? Easing.OutBack : Easing.OutQuart;

        root.updatePlayback();
        root.updateKenBurns();
        swapWatchdog.interval = root.swapDuration + 800;
        swapWatchdog.restart();
        swapAnimation.restart();
    }

    function finishTransition() {
        if (root.phase !== "transitioning")
            return;
        safetyTimer.stop();
        settleTimer.stop();
        swapWatchdog.stop();
        const oldIndex = root.front;
        const newIndex = 1 - oldIndex;
        const oldLayer = oldIndex === 0 ? layerA : layerB;
        const newLayer = newIndex === 0 ? layerA : layerB;
        const shown = newLayer.source;
        const ready = root.rendererReady(newIndex)
            || root.rendererFailed(newIndex) || newLayer.failed;
        if (ready) {
            newLayer.opacity = 1;
            newLayer.scale = 1;
            newLayer.slideOffset = 0;
            newLayer.layerActive = true;
            newLayer.preloading = false;
            newLayer.ready = true;
            root.cleanupIndex = -1;
            // Vaciar la saliente detiene su vídeo/GIF y libera el decodificador.
            root.resetLayer(oldLayer, oldIndex);
            newLayer.z = 0;
        } else {
            // Aún sin fotograma: la entrante queda oculta y la vieja sigue
            // visible (congelada, sin doble decodificación) hasta que
            // cleanupTimer libere la salida cuando la nueva pinte.
            newLayer.opacity = 0;
            newLayer.scale = 1;
            newLayer.slideOffset = 0;
            newLayer.layerActive = true;
            newLayer.preloading = false;
            newLayer.ready = false;
            oldLayer.layerActive = false;
            oldLayer.preloading = false;
            oldLayer.opacity = 1;
            oldLayer.scale = 1;
            oldLayer.slideOffset = 0;
            oldLayer.z = 0;
            newLayer.z = 1;
            root.cleanupIndex = oldIndex;
        }
        root.front = newIndex;
        root.shownSource = shown;
        root.incomingSource = "";
        root.stagedSource = "";
        root.phase = "idle";
        root.updatePlayback();
        root.updateKenBurns();
        root.pendingTarget = "";
        if (root.visible && WallpaperSettings.enabled
                && root.requestedSource !== root.shownSource)
            root.syncTarget();
    }

    // Si había una saliente retenida debajo de una entrante aún oculta, se
    // devuelve a frontal antes de empezar otra carga para no quedar en negro.
    function restoreHeldLayer() {
        if (root.cleanupIndex < 0)
            return;
        const heldIndex = root.cleanupIndex;
        const heldLayer = heldIndex === 0 ? layerA : layerB;
        const hiddenIndex = 1 - heldIndex;
        const hiddenLayer = hiddenIndex === 0 ? layerA : layerB;
        root.cleanupIndex = -1;
        if (heldLayer.source === "")
            return;
        root.resetLayer(hiddenLayer, hiddenIndex);
        heldLayer.layerActive = true;
        heldLayer.preloading = false;
        heldLayer.opacity = 1;
        heldLayer.scale = 1;
        heldLayer.slideOffset = 0;
        heldLayer.z = 0;
        root.front = heldIndex;
        root.shownSource = heldLayer.source;
        root.pendingTarget = "";
        // La capa recuperada vuelve a ser la frontal activa: reanudar su
        // vídeo/Ken Burns sin esperar a otro cambio de configuración.
        root.updatePlayback();
        root.updateKenBurns();
    }

    function syncTarget() {
        const target = WallpaperSettings.enabled
            ? root.requestedSource : "";
        if (target === "" || !root.visible) {
            root.abortAll();
            return;
        }
        if (root.cleanupIndex >= 0) {
            if (root.phase === "idle" && target === root.shownSource)
                return;
            if (root.phase === "idle")
                root.restoreHeldLayer();
        }
        if (root.phase === "transitioning") {
            root.pendingTarget = target === root.incomingSource ? "" : target;
            return;
        }
        if (root.phase === "loading" || root.phase === "settling") {
            if (target === root.stagedSource) {
                root.pendingTarget = "";
                return;
            }
            if (target === root.shownSource) {
                root.cancelLoading();
                return;
            }
            root.startLoading(target);
            return;
        }
        if (root.shownSource === "") {
            root.loadInitial(target);
            return;
        }
        if (target === root.shownSource) {
            root.pendingTarget = "";
            return;
        }
        root.startLoading(target);
    }

    function abortAll() {
        safetyTimer.stop();
        settleTimer.stop();
        root.phase = "idle";
        swapAnimation.stop();
        swapWatchdog.stop();
        root.swapToken++;
        root.cleanupIndex = -1;
        root.pendingTarget = "";
        root.incomingSource = "";
        root.stagedSource = "";
        root.shownSource = "";
        root.front = 0;
        root.resetLayer(layerA, 0);
        root.resetLayer(layerB, 1);
        root.updatePlayback();
        root.updateKenBurns();
    }

    onVisibleChanged: {
        if (root.visible) {
            root.syncTarget();
            root.updatePlayback();
            root.updateKenBurns();
        } else {
            // Al ocultarse (cambio de pantalla/escritorio o remapeo de la
            // superficie) no se destruye el fondo: sólo se pausa para volver
            // sin parpadeo ni recarga cuando la capa vuelve a ser visible.
            root.updatePlayback();
            root.updateKenBurns();
        }
    }

    Component.onCompleted: {
        root.syncTarget();
        root.updatePlayback();
        root.updateKenBurns();
    }

    Connections {
        target: WallpaperSettings
        function onEnabledChanged() {
            if (!WallpaperSettings.enabled)
                root.abortAll();
            else
                root.syncTarget();
        }
        function onCurrentChanged() {
            root.syncTarget();
        }
        function onKenBurnsChanged() {
            root.updateKenBurns();
        }
    }

    // ── Capa A ──────────────────────────────────────────────────────────
    Item {
        id: layerA

        anchors.fill: parent
        clip: true
        opacity: 0
        scale: 1
        property string source: ""
        property string kind: ""
        property bool layerActive: false
        property bool preloading: false
        property bool ready: false
        property bool failed: false
        property bool kbActive: false
        property real slideOffset: 0
        transform: Translate {
            x: layerA.slideOffset * layerA.width
        }

        Item {
            id: contentA

            anchors.fill: parent
            scale: 1
            transformOrigin: Item.Center
            transform: Translate {
                id: kbTranslateA
                x: 0
                y: 0
            }

            Image {
                id: imageA

                anchors.fill: parent
                visible: layerA.kind === "image"
                source: layerA.kind === "image"
                    ? WallpaperLogic.fileUrl(layerA.source) : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                mipmap: true
                cache: false
                smooth: true
                onStatusChanged: {
                    if (layerA.kind !== "image")
                        return;
                    if (status === Image.Ready || status === Image.Error)
                        root.checkLayerReady(0);
                }
            }

            AnimatedImage {
                id: animatedA

                anchors.fill: parent
                visible: layerA.kind === "animated"
                source: layerA.kind === "animated"
                    ? WallpaperLogic.fileUrl(layerA.source) : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
                playing: root.layerShouldAnimate(0)
                onStatusChanged: {
                    if (layerA.kind !== "animated")
                        return;
                    if (status === AnimatedImage.Ready
                            || status === AnimatedImage.Error)
                        root.checkLayerReady(0);
                }
            }

            VideoOutput {
                id: videoOutA

                anchors.fill: parent
                visible: root.mediaKind(layerA.kind)
                    && videoA.mediaStatus > MediaPlayer.NoMedia
                fillMode: VideoOutput.PreserveAspectCrop
            }

            MediaPlayer {
                id: videoA

                source: root.mediaKind(layerA.kind)
                    ? WallpaperLogic.fileUrl(layerA.source) : ""
                videoOutput: videoOutA
                audioOutput: null
                autoPlay: false
                loops: MediaPlayer.Infinite
                onSourceChanged: root.updatePlayback()
                onMediaStatusChanged: {
                    if (!root.mediaKind(layerA.kind)
                            || layerA.source === "")
                        return;
                    if (mediaStatus === MediaPlayer.InvalidMedia) {
                        if (layerA.source === root.stagedSource) {
                            root.layerFailed(0);
                        } else if (layerA.source === root.shownSource) {
                            layerA.failed = true;
                            layerA.ready = true;
                            root.updatePlayback();
                        }
                        return;
                    }
                    root.updatePlayback();
                    if (mediaStatus === MediaPlayer.LoadedMedia
                            || mediaStatus === MediaPlayer.BufferedMedia
                            || mediaStatus === MediaPlayer.BufferingMedia)
                        root.checkLayerReady(0);
                }
                onPlaybackStateChanged: {
                    if (!root.mediaKind(layerA.kind))
                        return;
                    if (playbackState === MediaPlayer.PlayingState) {
                        root.updatePlayback();
                        if (layerA.source !== "")
                            root.checkLayerReady(0);
                    } else if (hasVideo && playbackState === MediaPlayer.StoppedState) {
                        // Si el backend se quedó en Stopped tras cargar, se
                        // reintenta reproducir en el siguiente turno.
                        Qt.callLater(root.updatePlayback);
                    }
                }
                onHasVideoChanged: {
                    if (!hasVideo)
                        return;
                    root.updatePlayback();
                    if (root.mediaKind(layerA.kind)
                            && layerA.source !== "")
                        root.checkLayerReady(0);
                }
                onErrorOccurred: function(error, errorString) {
                    if (error === MediaPlayer.NoError
                            || !root.mediaKind(layerA.kind)
                            || layerA.source === "")
                        return;
                    console.warn("wallpaper: error de medio:",
                        String(errorString || ""));
                    if (layerA.source === root.stagedSource) {
                        root.layerFailed(0);
                    } else if (layerA.source === root.shownSource) {
                        layerA.failed = true;
                        layerA.ready = true;
                        root.updatePlayback();
                    }
                }
            }
        }

        // Ken Burns sólo para imágenes fijas, sobre el contenido interno:
        // no toca la opacidad, escala ni desplazamiento de la capa.
        ParallelAnimation {
            id: kenBurnsA

            running: layerA.kbActive
            onStopped: {
                contentA.scale = 1;
                kbTranslateA.x = 0;
                kbTranslateA.y = 0;
            }

            SequentialAnimation {
                loops: Animation.Infinite
                NumberAnimation {
                    target: contentA
                    property: "scale"
                    from: 1.02
                    to: 1.08
                    duration: 16000
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: contentA
                    property: "scale"
                    from: 1.08
                    to: 1.02
                    duration: 16000
                    easing.type: Easing.InOutSine
                }
            }
            SequentialAnimation {
                loops: Animation.Infinite
                NumberAnimation {
                    target: kbTranslateA
                    property: "x"
                    from: -root.width * 0.006
                    to: root.width * 0.006
                    duration: 13000
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: kbTranslateA
                    property: "x"
                    from: root.width * 0.006
                    to: -root.width * 0.006
                    duration: 13000
                    easing.type: Easing.InOutSine
                }
            }
            SequentialAnimation {
                loops: Animation.Infinite
                NumberAnimation {
                    target: kbTranslateA
                    property: "y"
                    from: -root.height * 0.004
                    to: root.height * 0.004
                    duration: 18000
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: kbTranslateA
                    property: "y"
                    from: root.height * 0.004
                    to: -root.height * 0.004
                    duration: 18000
                    easing.type: Easing.InOutSine
                }
            }
        }
    }

    // ── Capa B ──────────────────────────────────────────────────────────
    Item {
        id: layerB

        anchors.fill: parent
        clip: true
        opacity: 0
        scale: 1
        property string source: ""
        property string kind: ""
        property bool layerActive: false
        property bool preloading: false
        property bool ready: false
        property bool failed: false
        property bool kbActive: false
        property real slideOffset: 0
        transform: Translate {
            x: layerB.slideOffset * layerB.width
        }

        Item {
            id: contentB

            anchors.fill: parent
            scale: 1
            transformOrigin: Item.Center
            transform: Translate {
                id: kbTranslateB
                x: 0
                y: 0
            }

            Image {
                id: imageB

                anchors.fill: parent
                visible: layerB.kind === "image"
                source: layerB.kind === "image"
                    ? WallpaperLogic.fileUrl(layerB.source) : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                mipmap: true
                cache: false
                smooth: true
                onStatusChanged: {
                    if (layerB.kind !== "image")
                        return;
                    if (status === Image.Ready || status === Image.Error)
                        root.checkLayerReady(1);
                }
            }

            AnimatedImage {
                id: animatedB

                anchors.fill: parent
                visible: layerB.kind === "animated"
                source: layerB.kind === "animated"
                    ? WallpaperLogic.fileUrl(layerB.source) : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
                playing: root.layerShouldAnimate(1)
                onStatusChanged: {
                    if (layerB.kind !== "animated")
                        return;
                    if (status === AnimatedImage.Ready
                            || status === AnimatedImage.Error)
                        root.checkLayerReady(1);
                }
            }

            VideoOutput {
                id: videoOutB

                anchors.fill: parent
                visible: root.mediaKind(layerB.kind)
                    && videoB.mediaStatus > MediaPlayer.NoMedia
                fillMode: VideoOutput.PreserveAspectCrop
            }

            MediaPlayer {
                id: videoB

                source: root.mediaKind(layerB.kind)
                    ? WallpaperLogic.fileUrl(layerB.source) : ""
                videoOutput: videoOutB
                audioOutput: null
                autoPlay: false
                loops: MediaPlayer.Infinite
                onSourceChanged: root.updatePlayback()
                onMediaStatusChanged: {
                    if (!root.mediaKind(layerB.kind)
                            || layerB.source === "")
                        return;
                    if (mediaStatus === MediaPlayer.InvalidMedia) {
                        if (layerB.source === root.stagedSource) {
                            root.layerFailed(1);
                        } else if (layerB.source === root.shownSource) {
                            layerB.failed = true;
                            layerB.ready = true;
                            root.updatePlayback();
                        }
                        return;
                    }
                    root.updatePlayback();
                    if (mediaStatus === MediaPlayer.LoadedMedia
                            || mediaStatus === MediaPlayer.BufferedMedia
                            || mediaStatus === MediaPlayer.BufferingMedia)
                        root.checkLayerReady(1);
                }
                onPlaybackStateChanged: {
                    if (!root.mediaKind(layerB.kind))
                        return;
                    if (playbackState === MediaPlayer.PlayingState) {
                        root.updatePlayback();
                        if (layerB.source !== "")
                            root.checkLayerReady(1);
                    } else if (hasVideo && playbackState === MediaPlayer.StoppedState) {
                        // Si el backend se quedó en Stopped tras cargar, se
                        // reintenta reproducir en el siguiente turno.
                        Qt.callLater(root.updatePlayback);
                    }
                }
                onHasVideoChanged: {
                    if (!hasVideo)
                        return;
                    root.updatePlayback();
                    if (root.mediaKind(layerB.kind)
                            && layerB.source !== "")
                        root.checkLayerReady(1);
                }
                onErrorOccurred: function(error, errorString) {
                    if (error === MediaPlayer.NoError
                            || !root.mediaKind(layerB.kind)
                            || layerB.source === "")
                        return;
                    console.warn("wallpaper: error de medio:",
                        String(errorString || ""));
                    if (layerB.source === root.stagedSource) {
                        root.layerFailed(1);
                    } else if (layerB.source === root.shownSource) {
                        layerB.failed = true;
                        layerB.ready = true;
                        root.updatePlayback();
                    }
                }
            }
        }

        ParallelAnimation {
            id: kenBurnsB

            running: layerB.kbActive
            onStopped: {
                contentB.scale = 1;
                kbTranslateB.x = 0;
                kbTranslateB.y = 0;
            }

            SequentialAnimation {
                loops: Animation.Infinite
                NumberAnimation {
                    target: contentB
                    property: "scale"
                    from: 1.02
                    to: 1.08
                    duration: 16000
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: contentB
                    property: "scale"
                    from: 1.08
                    to: 1.02
                    duration: 16000
                    easing.type: Easing.InOutSine
                }
            }
            SequentialAnimation {
                loops: Animation.Infinite
                NumberAnimation {
                    target: kbTranslateB
                    property: "x"
                    from: -root.width * 0.006
                    to: root.width * 0.006
                    duration: 13000
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: kbTranslateB
                    property: "x"
                    from: root.width * 0.006
                    to: -root.width * 0.006
                    duration: 13000
                    easing.type: Easing.InOutSine
                }
            }
            SequentialAnimation {
                loops: Animation.Infinite
                NumberAnimation {
                    target: kbTranslateB
                    property: "y"
                    from: -root.height * 0.004
                    to: root.height * 0.004
                    duration: 18000
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    target: kbTranslateB
                    property: "y"
                    from: root.height * 0.004
                    to: -root.height * 0.004
                    duration: 18000
                    easing.type: Easing.InOutSine
                }
            }
        }
    }

    // ── Transición solapada tipo Ax-Less: la nueva entra sobre la vieja ──
    ParallelAnimation {
        id: swapAnimation

        onFinished: root.finishTransition()

        NumberAnimation {
            id: animNewOpacity
            property: "opacity"
            duration: root.swapDuration
            easing.type: Easing.OutQuart
        }
        NumberAnimation {
            id: animNewScale
            property: "scale"
            duration: root.swapDuration
            easing.type: root.incomingScaleEasing
        }
        NumberAnimation {
            id: animNewOffset
            property: "slideOffset"
            duration: root.swapDuration
            easing.type: Easing.OutQuart
        }
    }

    Timer {
        id: cleanupTimer

        interval: 150
        repeat: true
        running: root.cleanupIndex >= 0
        onTriggered: {
            if (root.cleanupIndex < 0)
                return;
            const newIndex = root.front;
            const newLayer = newIndex === 0 ? layerA : layerB;
            if (!root.rendererReady(newIndex)
                    && !root.rendererFailed(newIndex)
                    && !newLayer.failed)
                return;
            const oldIndex = root.cleanupIndex;
            const oldLayer = oldIndex === 0 ? layerA : layerB;
            root.cleanupIndex = -1;
            // La entrante se revela sólo cuando ya pintó de verdad.
            newLayer.opacity = 1;
            newLayer.scale = 1;
            newLayer.slideOffset = 0;
            newLayer.layerActive = true;
            newLayer.preloading = false;
            newLayer.ready = true;
            newLayer.z = 0;
            root.resetLayer(oldLayer, oldIndex);
            root.updatePlayback();
            root.updateKenBurns();
        }
    }

    Timer {
        id: safetyTimer
        interval: 3000
        repeat: false
        onTriggered: root.onSafetyTimeout(root.swapToken)
    }

    Timer {
        id: settleTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (root.phase === "settling")
                root.beginTransition();
        }
    }

    Timer {
        id: swapWatchdog
        interval: 1000
        repeat: false
        onTriggered: {
            if (root.phase === "transitioning")
                root.finishTransition();
        }
    }
}

/*
    Pantalla de bloqueo de Caparazón Shell (tema look-and-feel Plasma 6).

    KDE sigue verificando la contraseña (authenticator); este tema solo
    pinta. Lee el estilo activo de ~/.config/caparazon/style.json y la
    paleta de ~/.cache/caparazon/colors-<estilo>.json para seguir el
    acento sin regenerar nada. Si no puede, usa colores de reserva.
*/

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Effects

import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.workspace.components as PW
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.private.sessions
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

import "Phrases.js" as Phrases

Item {
    id: root

    // Propiedades mágicas que busca kscreenlocker.
    property bool debug: false
    property string notification: ""
    property bool viewVisible: false
    // Plasma 6.8+: kscreenlocker escribe esto cuando el bloqueo surte
    // efecto (inmediato al bloquear a mano; al final del periodo de
    // gracia en los bloqueos por inactividad). El tema debe declararlo
    // para recibirlo; en Plasma viejo se queda en false. Ver kscreenlocker
    // !352 y plasma-desktop !3891.
    property bool locked: false
    signal clearPassword()
    signal notificationRepeated()

    implicitWidth: 1920
    implicitHeight: 1080

    // ── Paleta dinámica ─────────────────────────────────────────────
    property color accent: "#b04df0"
    property color surface: "#14101c"
    property color surfaceHigh: "#241b33"
    property color fg: "#f4f0fa"
    property color fgDim: "#b9aed0"
    property string styleName: ""
    property string wallpaperPath: ""

    readonly property string homeDir: "/home/" + kscreenlocker_userName

    // El greeter bloquea XMLHttpRequest e Image remota/file: todo se lee
    // ejecutando comandos locales (DataSource executable) y las imagenes
    // viajan como data: URI en base64.
    property string coverData: ""
    property string wallpaperData: ""
    property string pendingArtUrl: ""
    // Cover alternado: la shell escribe cover.jpg y cover2.jpg por turnos;
    // al cambiar el archivo mas nuevo se cambia el source y QML recarga
    // sin cache, en vivo, sin rebloquear.
    property string coverSource: "cover.jpg"
    property real coverMtime: 0
    // Fondo igual: la shell escribe wallpaper-<unico>.jpg al cambiar la
    // imagen en Preferencias de KDE; aqui se sondea el mas nuevo.
    property string wallpaperSource: "wallpaper.jpg"
    property real wallpaperMtime: 0
    // Carrusel: la shell sincroniza la carpeta completa al paquete
    // (slide-*.jpg + slideshow.json) y aqui se rota solo estando
    // bloqueado, con el intervalo de KDE y fundido suave. Antes la
    // rotacion dependia de la shell desbloqueada y habia que
    // desbloquear y bloquear para ver la imagen nueva.
    property var slideFiles: []
    property int slideInterval: 900
    property string wallpaperPrev: ""
    property real wallpaperBlend: 1
    function setWallpaper(file) {
        if (!file || file === root.wallpaperSource)
            return;
        root.wallpaperPrev = root.wallpaperSource;
        root.wallpaperSource = file;
        blendAnim.restart();
    }
    function updateSlide() {
        if (root.slideFiles.length > 1 && root.slideInterval > 0) {
            const idx = Math.floor(Date.now() / 1000 / root.slideInterval)
                % root.slideFiles.length;
            root.setWallpaper(root.slideFiles[idx]);
        }
    }
    NumberAnimation {
        id: blendAnim
        target: root
        property: "wallpaperBlend"
        from: 0
        to: 1
        duration: 900
        easing.type: Easing.InOutQuad
    }
    Timer {
        interval: 1000
        running: root.viewVisible && root.slideFiles.length > 1
        repeat: true
        onTriggered: root.updateSlide()
    }
    // Avatar sincronizado dentro del paquete (el greeter bloquea file://
    // fuera de el); nombre unico al cambiar la foto de cuenta.
    property string avatarSource: ""
    property real avatarMtime: 0
    // Barritas de audio: niveles 0..1 ya remuestreados a 96 barras.
    property var barLevels: []
    property var barTargets: []

    P5Support.DataSource {
        id: execSource
        engine: "executable"
        connectedSources: []
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            const out = (data["stdout"] || "").trim();
            if (sourceName.indexOf("lockpalette") >= 0)
                root.applyPalette(out);
            else if (sourceName.indexOf("lockcover") >= 0) {
                if (out.length > 100)
                    root.coverData = "data:image/jpeg;base64," + out;
            } else if (sourceName.indexOf("lockbars") >= 0) {
                root.applyBars(out);
            }
        }
        function run(cmd) {
            if (connectedSources.indexOf(cmd) < 0)
                connectSource(cmd);
        }
    }

    function applyPalette(text) {
        try {
            const p = JSON.parse(text);
            root.styleName = p.style || "";
            if (p.coverFile && p.coverMtime
                    && p.coverMtime !== root.coverMtime) {
                root.coverMtime = p.coverMtime;
                root.coverSource = p.coverFile;
            }
            if (p.slideFiles !== undefined) {
                root.slideFiles = p.slideFiles || [];
                if (p.slideInterval)
                    root.slideInterval = p.slideInterval;
                root.updateSlide();
            }
            if (root.slideFiles.length <= 1 && p.wallpaperFile
                    && p.wallpaperMtime
                    && p.wallpaperMtime !== root.wallpaperMtime) {
                root.wallpaperMtime = p.wallpaperMtime;
                root.setWallpaper(p.wallpaperFile);
            }
            if (p.avatarFile !== undefined && p.avatarMtime !== undefined
                    && p.avatarMtime !== root.avatarMtime) {
                root.avatarMtime = p.avatarMtime;
                root.avatarSource = p.avatarFile;
            }
            const pal = p.palette || {};
            if (pal.surface) root.surface = pal.surface;
            if (pal.surfaceContainerHigh) root.surfaceHigh = pal.surfaceContainerHigh;
            if (pal.fgSurface) root.fg = pal.fgSurface;
            if (pal.fgSurfaceVariant) root.fgDim = pal.fgSurfaceVariant;
            // Mismo criterio que la shell: colors-<estilo>.json ya trae
            // primary.light (saturado) en variantes Mamba/Perla y
            // primary.dark (pastel) en OLED y demas estilos. Se usa tal
            // cual; aclararlo hacia blanco convertia el acento Mamba en
            // un tono pastel tipo OLED.
            if (pal.primary) root.accent = pal.primary;
        } catch (e) {}
    }

    function loadPalette() {
        execSource.run("python3 -c \"import json,os,re;"
            + "h=os.path.expanduser('~');"
            + "st=json.load(open(h+'/.config/caparazon/style.json')).get('style','');"
            + "pal={};"
            + "f=h+'/.cache/caparazon/colors-'+st+'.json';"
            + "pal=json.load(open(f)) if os.path.exists(f) else {};"
            + "rc=open(h+'/.config/kscreenlockerrc').read();"
            + "m=re.search(r'^Image=(.+)$',rc,re.M);"
            + "d=h+'/.local/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen/';"
            + "import glob;"
            + "cs=[(os.path.getmtime(f),os.path.basename(f)) for f in glob.glob(d+'cover*.jpg')];"
            + "cm,cf=max(cs) if cs else (0,'cover.jpg');"
            + "ws=[(os.path.getmtime(f),os.path.basename(f)) for f in glob.glob(d+'wallpaper*.jpg')];"
            + "wm,wf=max(ws) if ws else (0,'wallpaper.jpg');"
            + "av=[(os.path.getmtime(f),os.path.basename(f)) for f in glob.glob(d+'avatar-*.jpg')];"
            + "am,af=max(av) if av else (0,'');"
            + "sl=json.load(open(d+'slideshow.json')) if os.path.exists(d+'slideshow.json') else {};"
            + "print(json.dumps({'style':st,'palette':pal,'coverFile':cf,'coverMtime':cm,"
            + "'wallpaperFile':wf,'wallpaperMtime':wm,'avatarFile':af,'avatarMtime':am,"
            + "'slideFiles':sl.get('files',[]),'slideInterval':sl.get('interval',900)}))\" # lockpalette");
    }

    function fetchCover(url) {
        if (!url || url === pendingArtUrl)
            return;
        pendingArtUrl = url;
        if (url.indexOf("file://") === 0) {
            execSource.run("base64 -w0 '" + url.substring(7) + "' # lockcover");
        } else {
            execSource.run("curl -fsSL --max-time 8 '" + url
                + "' | base64 -w0 # lockcover");
        }
    }
    onPlayerChanged: if (player) fetchCover(player.artUrl)

    // ── Reloj y frase ───────────────────────────────────────────────
    property date now: new Date()
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }
    readonly property string hourText: { const h = now.getHours() % 12 === 0 ? 12 : now.getHours() % 12; return (h < 10 ? "0" : "") + h; }
    readonly property string minuteText: Qt.formatTime(now, "mm")
    readonly property string dateText: {
        const days = ["DOMINGO","LUNES","MARTES","MIÉRCOLES","JUEVES","VIERNES","SÁBADO"];
        const months = ["ENE","FEB","MAR","ABR","MAY","JUN","JUL","AGO","SEP","OCT","NOV","DIC"];
        return days[now.getDay()] + " · " + now.getDate() + " "
            + months[now.getMonth()] + " " + now.getFullYear();
    }
    readonly property var phrase: Phrases.phraseFor(now)

    // ── Música (MPRIS) ──────────────────────────────────────────────
    property var player: null
    readonly property bool musicPlaying: player !== null
        && player.playbackStatus === Mpris.PlaybackStatus.Playing

    Repeater {
        model: Mpris.MultiplexerModel {}
        delegate: Item {
            visible: false
            Component.onCompleted: root.refreshPlayer()
            Component.onDestruction: root.refreshPlayer()
            Connections {
                target: model
                function onPlaybackStatusChanged() { root.refreshPlayer(); }
                function onTrackChanged() { root.refreshPlayer(); }
                function onArtUrlChanged() { root.refreshPlayer(); }
            }
            property var m: model
        }
        id: players
    }
    function refreshPlayer() {
        let best = null;
        for (let i = 0; i < players.count; i++) {
            const item = players.itemAt(i);
            if (!item) continue;
            const m = item.m;
            if (m.playbackStatus === Mpris.PlaybackStatus.Playing) { best = m; break; }
            if (!best && m.track) best = m;
        }
        player = best;
        if (best) fetchCover(best.artUrl);
    }

    SessionManagement { id: sessionManagement }

    // Igual que el tema oficial de Plasma: al suspender, limpiar la
    // contraseña del campo.
    Connections {
        target: sessionManagement
        function onAboutToSuspend() {
            root.clearPassword();
        }
    }

    // ── Autenticación ───────────────────────────────────────────────
    property string errorText: ""
    // Arranques redundantes de la autenticación: en Plasma viejo el
    // prompt de PAM a veces no llegaba y respond() se ignoraba (ni
    // Enter ni el botón desbloqueaban). Ahora arranca en cinco sitios:
    // viewVisible, locked (Plasma 6.8+), el primer tecleo, submit() y
    // el latido de abajo. Si se envía la contraseña sin prompt activo
    // queda en cola y se responde en cuanto el prompt aparece (o al
    // limpiarse pamTimeout, en Plasma 6.8+).
    property bool promptReady: false
    property string pendingPassword: ""
    function ensureAuthenticating() {
        if (!root.promptReady)
            authenticator.startAuthenticating();
    }
    Connections {
        target: authenticator
        function onFailed(kind) {
            if (kind !== 0) return;
            root.errorText = "Contraseña incorrecta";
            root.promptReady = false;
            root.pendingPassword = "";
            shake.start();
            graceTimer.restart();
        }
        function onSucceeded() {
            // Detener primero los procesos pendientes (timeouts, etc.),
            // igual que el tema oficial de Plasma.
            authenticator.stopAuthenticating();
            // PAM ya dio OK: la sesión está autenticada, salir. El viejo
            // guard "if (hadPrompt)" dejaba la pantalla colgada en cuentas
            // sin contraseña y en Plasma donde la propiedad no existe.
            Qt.quit();
        }
        function onInfoMessageChanged() {
            if (authenticator.infoMessage)
                root.notification = authenticator.infoMessage;
        }
        function onErrorMessageChanged() {
            if (authenticator.errorMessage)
                root.errorText = authenticator.errorMessage;
        }
        function onPromptChanged() {
            if (authenticator.prompt)
                root.notification = authenticator.prompt;
        }
        function onPromptForSecretChanged() {
            root.promptReady = true;
            passwordField.forceActiveFocus();
            if (root.pendingPassword !== "") {
                const pw = root.pendingPassword;
                root.pendingPassword = "";
                authenticator.respond(pw);
            }
        }
    }
    Timer {
        id: graceTimer
        interval: 1200
        onTriggered: {
            root.clearPassword();
            authenticator.startAuthenticating();
        }
    }
    onClearPassword: {
        passwordField.text = "";
        passwordField.forceActiveFocus();
    }
    onViewVisibleChanged: {
        if (viewVisible) {
            loadPalette();
            authenticator.startAuthenticating();
            passwordField.forceActiveFocus();
        }
    }
    // Plasma 6.8+: kscreenlocker avisa cuando el bloqueo surte efecto.
    // En bloqueos por inactividad esto llega al final del periodo de
    // gracia, que es cuando PAM puede empezar de verdad; en los manuales
    // es inmediato. En Plasma viejo la propiedad no se escribe y este
    // manejador queda inerte.
    onLockedChanged: {
        if (locked)
            authenticator.startAuthenticating();
    }

    // Latido (igual que el tema oficial de Plasma 6.8): mientras el
    // bloqueo está visible y no hay prompt activo, re-arma la
    // autenticación cada segundo. En CachyOS/Plasma 6.8 revive
    // conversaciones PAM que murieron o quedaron en el aire; se pausa
    // en cuanto hay prompt (mientras se escribe) y al desbloquear.
    Timer {
        id: authHeartbeat
        interval: 1000
        running: root.viewVisible && !root.promptReady
            && authenticator.unlocked !== true
        repeat: true
        onTriggered: authenticator.startAuthenticating()
    }

    // Plasma 6.8+: si PAM está en ventana de timeout, submit() encola la
    // contraseña; este vigilante la responde en cuanto la ventana se
    // limpia. En Plasma viejo pamTimeout no existe (undefined) y el
    // vigilante ni se activa — sin señal que declare y sin ruido en el
    // journal.
    Timer {
        id: pamTimeoutWatcher
        interval: 250
        running: root.viewVisible
            && authenticator.pamTimeout !== undefined
        repeat: true
        onTriggered: {
            if (!authenticator.pamTimeout && root.pendingPassword !== "") {
                const pw = root.pendingPassword;
                root.pendingPassword = "";
                authenticator.respond(pw);
            }
        }
    }
    Timer {
        interval: 1500
        running: root.viewVisible
        repeat: true
        onTriggered: root.loadPalette()
    }
    // Barritas en vivo: waves.json lo publica spectrumfeed.py a ~30 fps
    // mientras suena musica (la shell mantiene el sampler). Aqui solo se
    // lee el archivo chico a 10 Hz y se suaviza a ~30 fps en QML.
    function applyBars(text) {
        try {
            const spec = JSON.parse(text).spec || [];
            const bars = 96;
            const out = [];
            for (let i = 0; i < bars; ++i) {
                const from = Math.floor(i * spec.length / bars);
                const to = Math.max(from + 1, Math.floor((i + 1) * spec.length / bars));
                let peak = 0;
                for (let j = from; j < to && j < spec.length; ++j)
                    peak = Math.max(peak, Number(spec[j]) || 0);
                out.push(Math.min(1, Math.pow(peak / 255, 0.72) * 1.25));
            }
            root.barTargets = out;
        } catch (e) {}
    }
    Timer {
        interval: 100
        running: root.viewVisible && root.musicPlaying
        repeat: true
        onTriggered: execSource.run("cat ~/.cache/caparazon/waves.json # lockbars")
    }
    Timer {
        interval: 33
        running: root.viewVisible && root.musicPlaying
        repeat: true
        onTriggered: {
            const cur = root.barLevels.slice();
            const tgt = root.barTargets;
            for (let i = 0; i < 96; ++i) {
                const t = i < tgt.length ? tgt[i] : 0;
                const c = i < cur.length ? cur[i] : 0;
                cur[i] = c + (t - c) * (t > c ? 0.55 : 0.16);
            }
            root.barLevels = cur;
        }
    }
    Component.onCompleted: {
        loadPalette();
        // Sin arrancar la autenticación aquí: en Plasma 6.8 el arranque
        // en carga corre antes de que el greeter esté listo y, en
        // bloqueos por inactividad, lanza una conversación PAM durante el
        // periodo de gracia que no se puede cancelar (kscreenlocker !352
        // y plasma-desktop !3891). Arrancan: viewVisible, locked, el
        // primer tecleo, submit() y el latido.
        passwordField.forceActiveFocus();
    }

    // ── Fondo: wallpaper difuminado, teñido por la carátula ─────────
    Rectangle { anchors.fill: parent; color: root.surface }
    Image {
        id: bgWallpaperPrev
        anchors.fill: parent
        source: root.wallpaperPrev
        fillMode: Image.PreserveAspectCrop
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: bgWallpaperPrev
        blurEnabled: true
        blur: 1.0
        blurMax: 64
        saturation: 0.25
        opacity: (root.musicPlaying ? 0.35 : 0.8) * (1 - root.wallpaperBlend)
    }
    Image {
        id: bgWallpaper
        anchors.fill: parent
        source: root.wallpaperSource
        fillMode: Image.PreserveAspectCrop
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: bgWallpaper
        blurEnabled: true
        blur: 1.0
        blurMax: 64
        saturation: 0.25
        opacity: (root.musicPlaying ? 0.35 : 0.8)
            * (root.wallpaperPrev === "" ? 1 : root.wallpaperBlend)
    }
    Image {
        id: bgCover
        anchors.fill: parent
        source: root.coverSource
        fillMode: Image.PreserveAspectCrop
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: bgCover
        blurEnabled: true
        blur: 1.0
        blurMax: 96
        saturation: 0.45
        opacity: root.musicPlaying ? 0.75 : 0
        Behavior on opacity { NumberAnimation { duration: 700 } }
    }
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0.35
    }

    // Franja de espectro a todo lo ancho, al ras del borde inferior,
    // detras de los elementos y delante del fondo.
    Row {
        id: spectrumStrip
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: root.height * 0.13
        spacing: 3
        opacity: root.musicPlaying ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
        Repeater {
            model: 96
            delegate: Rectangle {
                readonly property real level: index < root.barLevels.length
                    ? root.barLevels[index] : 0
                width: (spectrumStrip.width - 95 * spectrumStrip.spacing) / 96
                height: 4 + level * (spectrumStrip.height - 4)
                radius: width / 2
                anchors.bottom: parent.bottom
                color: root.accent
                opacity: 0.22 + level * 0.38
            }
        }
    }

    // ── Zona izquierda: reloj / música ──────────────────────────────
    Item {
        id: leftZone
        anchors {
            left: parent.left
            leftMargin: parent.width * 0.07
            top: parent.top
            bottom: parent.bottom
            right: accessCard.left
            rightMargin: 40
        }

        // Reloj apilado gigante (sin música)
        Column {
            id: stackedClock
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
                verticalCenterOffset: -40
            }
            spacing: -root.height * 0.045
            opacity: root.musicPlaying ? 0 : 1
            scale: root.musicPlaying ? 0.92 : 1
            Behavior on opacity { NumberAnimation { duration: 500 } }
            Behavior on scale { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
            Text {
                text: root.hourText
                color: "#ffffff"
                font.pixelSize: root.height * 0.30
                font.weight: Font.ExtraBold
                font.family: "Noto Sans"
            }
            Text {
                text: root.minuteText
                color: root.accent
                font.pixelSize: root.height * 0.30
                font.weight: Font.ExtraBold
                font.family: "Noto Sans"
                Behavior on color { ColorAnimation { duration: 400 } }
            }
        }

        // Carátula con vinilo (con música)
        Item {
            id: coverZone
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
                verticalCenterOffset: -70
            }
            width: root.height * 0.42
            height: width
            opacity: root.musicPlaying ? 1 : 0
            scale: root.musicPlaying ? 1 : 0.92
            Behavior on opacity { NumberAnimation { duration: 500 } }
            Behavior on scale { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }

            // Vinilo asomando a la derecha, girando. Mismo diseno que
            // modules/music/VinylDisc.qml: cuerpo pintado en Canvas con
            // brillo conico asimetrico (dos destellos) para que el giro
            // se note, surcos y etiqueta con la caratula local.
            Item {
                id: vinyl
                width: coverZone.width * 0.92
                height: width
                x: coverZone.width * 0.38
                anchors.verticalCenter: parent.verticalCenter
                Canvas {
                    anchors.fill: parent
                    onWidthChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const w = width, c = w / 2, r = c - 1;
                        const full = 2 * Math.PI;
                        ctx.fillStyle = "#141414";
                        ctx.beginPath(); ctx.arc(c, c, r, 0, full); ctx.fill();
                        const g = ctx.createConicalGradient(c, c, 0);
                        g.addColorStop(0.00, "rgba(255,255,255,0)");
                        g.addColorStop(0.05, "rgba(255,255,255,0.22)");
                        g.addColorStop(0.13, "rgba(255,255,255,0)");
                        g.addColorStop(0.50, "rgba(255,255,255,0)");
                        g.addColorStop(0.55, "rgba(255,255,255,0.15)");
                        g.addColorStop(0.63, "rgba(255,255,255,0)");
                        g.addColorStop(1.00, "rgba(255,255,255,0)");
                        ctx.fillStyle = g;
                        ctx.beginPath(); ctx.arc(c, c, r, 0, full); ctx.fill();
                        ctx.lineWidth = 1;
                        ctx.strokeStyle = "rgba(255,255,255,0.08)";
                        for (let k = 0; k < 6; ++k) {
                            ctx.beginPath();
                            ctx.arc(c, c, r * (0.94 - k * 0.075), 0, full);
                            ctx.stroke();
                        }
                        ctx.strokeStyle = "#2e2e2e";
                        ctx.beginPath(); ctx.arc(c, c, r, 0, full); ctx.stroke();
                    }
                }
                Image {
                    anchors.centerIn: parent
                    width: vinyl.width * 0.46
                    height: width
                    source: root.coverSource
                    fillMode: Image.PreserveAspectCrop
                    layer.enabled: true
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: vinylMask }
                }
                Item {
                    id: vinylMask
                    anchors.centerIn: parent
                    width: vinyl.width * 0.46
                    height: width
                    visible: false
                    layer.enabled: true
                    Rectangle { anchors.fill: parent; radius: width / 2; color: "#fff" }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: vinyl.width * 0.46 + 4
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: 2
                    border.color: root.accent
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 10; height: 10; radius: 5
                    color: root.surface
                    border.width: 1
                    border.color: "#141414"
                }
                Timer {
                    interval: 16
                    running: root.musicPlaying
                    repeat: true
                    onTriggered: vinyl.rotation = (vinyl.rotation + 0.55) % 360
                }
            }
            Image {
                id: coverArt
                width: coverZone.width
                height: width
                source: root.coverSource
                fillMode: Image.PreserveAspectCrop
                layer.enabled: true
                layer.effect: MultiEffect { maskEnabled: true; maskSource: coverMask }
            }
            Item {
                id: coverMask
                width: coverZone.width
                height: width
                visible: false
                layer.enabled: true
                Rectangle { anchors.fill: parent; radius: 28; color: "#fff" }
            }
        }

        // Título/artista y controles bajo la carátula
        Column {
            anchors {
                left: parent.left
                top: coverZone.bottom
                topMargin: 26
            }
            spacing: 4
            opacity: root.musicPlaying ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 500 } }
            Text {
                text: root.player ? root.player.track : ""
                color: "#ffffff"
                font.pixelSize: 30
                font.weight: Font.Bold
                font.family: "Noto Sans"
                elide: Text.ElideRight
                width: leftZone.width * 0.8
            }
            Text {
                text: root.player ? (root.player.artist || root.player.identity) : ""
                color: root.fgDim
                font.pixelSize: 20
                font.family: "Noto Sans"
                elide: Text.ElideRight
                width: leftZone.width * 0.8
            }
            Row {
                spacing: 14
                topPadding: 10
                Repeater {
                    model: [
                        { icon: "media-skip-backward", action: "prev" },
                        { icon: "media-playback-pause", action: "playpause" },
                        { icon: "media-skip-forward", action: "next" }
                    ]
                    delegate: Rectangle {
                        width: 54; height: 54; radius: 27
                        color: modelData.action === "playpause"
                            ? root.accent : Qt.rgba(1,1,1,0.12)
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 26; height: 26
                            source: modelData.icon
                            color: "#ffffff"
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (!root.player) return;
                                if (modelData.action === "prev") root.player.container.Previous();
                                else if (modelData.action === "next") root.player.container.Next();
                                else root.player.container.PlayPause();
                            }
                        }
                    }
                }
            }
        }

        // Fecha y frase (sin música) / reloj horizontal (con música)
        Column {
            anchors {
                left: parent.left
                bottom: parent.bottom
                bottomMargin: root.height * 0.09
            }
            spacing: 8
            Text {
                visible: root.musicPlaying
                text: root.hourText + ":" + root.minuteText
                color: "#ffffff"
                font.pixelSize: 54
                font.weight: Font.ExtraBold
                font.family: "Noto Sans"
            }
            Text {
                text: root.dateText
                color: "#ffffff"
                font.pixelSize: 21
                font.weight: Font.Bold
                font.family: "Noto Sans"
                font.letterSpacing: 3
            }
            Text {
                visible: !root.musicPlaying
                text: "«" + root.phrase.quote + "» — " + root.phrase.character
                color: root.fgDim
                font.pixelSize: 19
                font.family: "Noto Sans"
                wrapMode: Text.WordWrap
                width: leftZone.width * 0.85
            }
        }
    }

    // ── Tarjeta de acceso ───────────────────────────────────────────
    // Diseno unificado, independiente del estilo de la shell: fondo
    // real del desbloqueo (imagen de KDE, o caratula con musica)
    // difuminado con velo oscuro; solo el acento sigue el color del
    // estilo activo. El avatar en circulito si es la foto de perfil.
    Rectangle {
        id: accessCard
        width: 400
        height: cardColumn.implicitHeight + 64
        radius: 36
        color: Qt.rgba(0.05, 0.05, 0.07, 0.88)
        border.color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.35)
        border.width: 1.5
        anchors {
            right: parent.right
            rightMargin: parent.width * 0.06
            verticalCenter: parent.verticalCenter
        }
        transform: Translate { id: shakeTranslate }
        SequentialAnimation {
            id: shake
            NumberAnimation { target: shakeTranslate; property: "x"; to: -12; duration: 50 }
            NumberAnimation { target: shakeTranslate; property: "x"; to: 12; duration: 90 }
            NumberAnimation { target: shakeTranslate; property: "x"; to: -8; duration: 80 }
            NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 70 }
        }
        // Fondo: misma fuente que el fondo general (imagen de KDE
        // sincronizada, o caratula en vivo con musica), ampliada y
        // difuminada, recortada a la tarjeta.
        Item {
            anchors.fill: parent
            layer.enabled: true
            layer.effect: MultiEffect { maskEnabled: true; maskSource: cardMask }
            Image {
                anchors.fill: parent
                anchors.margins: -48
                source: root.wallpaperPrev
                fillMode: Image.PreserveAspectCrop
                opacity: (root.musicPlaying ? 0.35 : 0.9)
                    * (1 - root.wallpaperBlend)
                layer.enabled: true
                layer.effect: MultiEffect {
                    blurEnabled: true; blur: 1.0; blurMax: 72
                    saturation: 0.35
                }
            }
            Image {
                anchors.fill: parent
                anchors.margins: -48
                source: root.wallpaperSource
                fillMode: Image.PreserveAspectCrop
                opacity: (root.musicPlaying ? 0.35 : 0.9)
                    * (root.wallpaperPrev === "" ? 1 : root.wallpaperBlend)
                layer.enabled: true
                layer.effect: MultiEffect {
                    blurEnabled: true; blur: 1.0; blurMax: 72
                    saturation: 0.35
                }
            }
            Image {
                anchors.fill: parent
                anchors.margins: -48
                source: root.coverSource
                fillMode: Image.PreserveAspectCrop
                opacity: root.musicPlaying ? 0.9 : 0
                Behavior on opacity { NumberAnimation { duration: 700 } }
                layer.enabled: true
                layer.effect: MultiEffect {
                    blurEnabled: true; blur: 1.0; blurMax: 72
                    saturation: 0.5
                }
            }
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.5)
            }
        }
        Item {
            id: cardMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Rectangle { anchors.fill: parent; radius: 36; color: "#fff" }
        }

        Column {
            id: cardColumn
            anchors {
                left: parent.left; right: parent.right
                top: parent.top
                margins: 32
            }
            spacing: 14

            Item {
                width: 104; height: 104
                anchors.horizontalCenter: parent.horizontalCenter
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    border.color: root.accent
                    border.width: 3
                }
                Image {
                    anchors.centerIn: parent
                    width: 94; height: 94
                    source: root.avatarSource
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                    layer.enabled: true
                    layer.effect: MultiEffect { maskEnabled: true; maskSource: avatarMask }
                }
                Item {
                    id: avatarMask
                    anchors.centerIn: parent
                    width: 94; height: 94
                    visible: false
                    layer.enabled: true
                    Rectangle { anchors.fill: parent; radius: width / 2; color: "#fff" }
                }
                Text {
                    anchors.centerIn: parent
                    visible: root.avatarSource === ""
                    text: kscreenlocker_userName.charAt(0).toUpperCase()
                    color: "#ffffff"
                    font.pixelSize: 44
                    font.weight: Font.Bold
                    font.family: "Noto Sans"
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: kscreenlocker_userName
                color: "#ffffff"
                font.pixelSize: 26
                font.weight: Font.Bold
                font.family: "Noto Sans"
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.errorText !== "" ? root.errorText
                    : (root.notification !== "" ? root.notification
                       : "Escribe tu contraseña")
                color: root.errorText !== "" ? "#ff8a80" : root.fgDim
                font.pixelSize: 15
                font.family: "Noto Sans"
                wrapMode: Text.WordWrap
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
            }

            Row {
                spacing: 10
                width: parent.width
                Rectangle {
                    width: parent.width - 62
                    height: 52
                    radius: 26
                    color: Qt.rgba(0, 0, 0, 0.45)
                    border.color: passwordField.activeFocus
                        ? root.accent : Qt.rgba(1,1,1,0.18)
                    border.width: 1.5
                    TextInput {
                        id: passwordField
                        anchors {
                            fill: parent
                            leftMargin: 20
                            rightMargin: 16
                        }
                        verticalAlignment: TextInput.AlignVCenter
                        color: "#ffffff"
                        font.pixelSize: 17
                        font.family: "Noto Sans"
                        echoMode: showPassword.checked
                            ? TextInput.Normal : TextInput.Password
                        passwordCharacter: "●"
                        focus: true
                        clip: true
                        onAccepted: root.submit()
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: passwordField.text === ""
                            text: "Contraseña"
                            color: root.fgDim
                            font.pixelSize: 17
                            font.family: "Noto Sans"
                        }
                    }
                }
                Rectangle {
                    width: 52; height: 52; radius: 26
                    color: root.accent
                    Text {
                        anchors.centerIn: parent
                        text: "→"
                        color: "#ffffff"
                        font.pixelSize: 24
                        font.weight: Font.Bold
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.submit()
                    }
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10
                // Idioma de teclado
                Rectangle {
                    visible: layoutSwitcher.hasMultipleKeyboardLayouts
                    width: layoutLabel.implicitWidth + 34
                    height: 38
                    radius: 19
                    color: Qt.rgba(1,1,1,0.10)
                    PW.KeyboardLayoutSwitcher {
                        id: layoutSwitcher
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                    }
                    Text {
                        id: layoutLabel
                        anchors.centerIn: parent
                        text: "⌨ " + layoutSwitcher.layoutNames.shortName.toUpperCase()
                        color: "#ffffff"
                        font.pixelSize: 14
                        font.family: "Noto Sans"
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            layoutSwitcher.keyboardLayout.switchToNextLayout();
                            passwordField.forceActiveFocus();
                        }
                    }
                }
                // Mostrar contraseña
                Rectangle {
                    width: showLabel.implicitWidth + 34
                    height: 38
                    radius: 19
                    color: showPassword.checked
                        ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.35)
                        : Qt.rgba(1,1,1,0.10)
                    Text {
                        id: showLabel
                        anchors.centerIn: parent
                        text: "👁 Mostrar"
                        color: "#ffffff"
                        font.pixelSize: 14
                        font.family: "Noto Sans"
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            showPassword.checked = !showPassword.checked;
                            passwordField.forceActiveFocus();
                        }
                    }
                    Item { id: showPassword; property bool checked: false }
                }
            }
        }
    }

    function submit() {
        if (passwordField.text === "")
            return;
        root.errorText = "";
        if (root.promptReady) {
            // Plasma 6.8+: si PAM está en ventana de timeout la
            // contraseña se encola y onPamTimeoutChanged la responde al
            // limpiarse. En Plasma viejo pamTimeout no existe y se
            // responde directamente, como siempre.
            if (authenticator.pamTimeout === true) {
                root.pendingPassword = passwordField.text;
            } else {
                authenticator.respond(passwordField.text);
            }
        } else {
            // Sin prompt activo respond() se pierde (bug CachyOS):
            // encola y arranca la autenticación; onPromptForSecretChanged
            // responde en cuanto PAM pida la contraseña.
            root.pendingPassword = passwordField.text;
            authenticator.startAuthenticating();
        }
    }

    // ── Abajo a la derecha: suspender / cambiar usuario / apagar ───
    // Aviso visible de la accion en curso: antes los botones no decian
    // nada al clic y parecia que no servian.
    property string sessionStatus: ""
    property string shutdownArmed: ""
    Timer {
        id: sessionStatusTimer
        interval: 4000
        onTriggered: { root.sessionStatus = ""; root.shutdownArmed = ""; }
    }
    function sessionAction(action) {
        if (action === "suspend") {
            root.sessionStatus = "Suspendiendo…";
            sessionStatusTimer.restart();
            sessionManagement.suspend();
        } else if (action === "switch") {
            root.sessionStatus = "Cambiando de usuario…";
            sessionStatusTimer.restart();
            sessionManagement.switchUser();
        } else if (root.shutdownArmed !== "shutdown") {
            // Primer clic: confirmar. El dialogo de KDE no puede salir
            // sobre el bloqueo, por eso requestShutdown() a secas no
            // hacia nada visible.
            root.shutdownArmed = "shutdown";
            root.sessionStatus = "Toca otra vez para apagar";
            sessionStatusTimer.restart();
        } else {
            root.shutdownArmed = "";
            root.sessionStatus = "Apagando…";
            sessionStatusTimer.restart();
            // ConfirmationMode.Skip = 1: sin dialogo, ya confirmamos aqui.
            sessionManagement.requestShutdown(1);
        }
    }
    Rectangle {
        visible: root.sessionStatus !== ""
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: 104
        }
        width: sessionStatusText.implicitWidth + 36
        height: 40; radius: 20
        color: Qt.rgba(0, 0, 0, 0.55)
        border.color: root.accent
        Text {
            id: sessionStatusText
            anchors.centerIn: parent
            text: root.sessionStatus
            color: "#ffffff"
            font.pixelSize: 15
            font.bold: true
        }
    }
    Row {
        anchors {
            right: parent.right
            rightMargin: parent.width * 0.06
            bottom: parent.bottom
            bottomMargin: 36
        }
        spacing: 12
        Repeater {
            model: [
                { icon: "system-suspend", label: "Suspender", action: "suspend" },
                { icon: "system-switch-user", label: "Cambiar usuario", action: "switch" },
                { icon: "system-shutdown", label: "Apagar", action: "shutdown" }
            ]
            delegate: Item {
                visible: modelData.action === "suspend" ? sessionManagement.canSuspend
                    : modelData.action === "switch" ? sessionManagement.canSwitchUser
                    : sessionManagement.canShutdown
                width: 52; height: 52
                Rectangle {
                    anchors.fill: parent
                    radius: 26
                    color: root.shutdownArmed === modelData.action
                        ? root.accent : Qt.rgba(0, 0, 0, 0.40)
                    border.color: Qt.rgba(1,1,1,0.16)
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 24; height: 24
                        source: modelData.icon
                        color: "#ffffff"
                    }
                }
                Text {
                    visible: buttonMouse.containsMouse
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        bottom: parent.top
                        bottomMargin: 8
                    }
                    text: modelData.label
                    color: "#ffffff"
                    font.pixelSize: 13
                    font.bold: true
                    style: Text.Outline
                    styleColor: Qt.rgba(0,0,0,0.7)
                }
                MouseArea {
                    id: buttonMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.sessionAction(modelData.action)
                }
            }
        }
    }

    // Capturar teclas para mantener el foco en la contraseña
    Keys.onPressed: event => {
        root.ensureAuthenticating();
        if (!passwordField.activeFocus)
            passwordField.forceActiveFocus();
        event.accepted = false;
    }
}

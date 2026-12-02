import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../profile"
import "../../theme"
import "../icons"
import "../icons/BarIcons.js" as BarIcons
import "../music"
import "../music/ArtUrls.js" as ArtUrls
import "./BluetoothDevice.js" as BluetoothDevice
import "./Greeting.js" as Greeting
import "./StyleCycle.js" as StyleCycle
import "./WifiNetworks.js" as WifiNetworks

// Categoría "Configs rápidas" del menú secundario: cabecera con perfil y
// reloj, sliders de volumen, micrófono y brillo, y tiles de las radios,
// perfil de energía, capturas y grabación.
//
// El panel no habla con D-Bus de KDE: brillo, captura y grabación pasan por
// `caparazon-wm`; el audio y las radios usan los servicios de Quickshell.
Item {
    id: root

    // Estado global de la shell (no molestar, mantener despierto).
    property var quickState: null

    // Hay un menú secundario por pantalla, así que hay un panel por
    // pantalla: sólo el que está en pantalla activa consulta y sondea.
    property bool active: false

    signal powerRequested()

    readonly property var clockLocale: Qt.locale("es_MX")

    // ── Audio ─────────────────────────────────────────────────────────
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property real sinkVolume: root.sink && root.sink.audio
        ? root.sink.audio.volume : 0
    readonly property bool sinkMuted: root.sink && root.sink.audio
        ? root.sink.audio.muted : false

    // Dispositivos de audio para los submenús: sin monitores ni streams, el
    // activo primero y luego por nombre visible.
    property bool showSinks: false
    property bool showSources: false
    readonly property var sinkNodes: root.sortedNodes(
        root.audioNodes(true), Pipewire.defaultAudioSink)
    readonly property var sourceNodes: root.sortedNodes(
        root.audioNodes(false), Pipewire.defaultAudioSource)
    readonly property string checkIcon: IconResolver.firstOf([
        "emblem-ok", "checkmark", "dialog-ok-apply"
    ])
    readonly property string chevronIcon: IconResolver.firstOf([
        "pan-down", "go-down"
    ])

    // ── Luz nocturna ──────────────────────────────────────────────────
    // Un clic recorre apagada → suave → media → fuerte (como el perfil).
    readonly property var nightLightChoices: ["off", "soft", "medium", "strong"]
    property bool bluetoothMenuOpen: false
    property bool networkMenuOpen: false
    property string nightLightLevel: ""
    // Nivel pedido que todavía no ha llegado al compositor: si se pulsa otra
    // vez mientras se aplica, aquí espera su turno en vez de perderse.
    property string nightLightPending: ""
    property bool nightLightAvailable: true

    function audioNodes(sinks) {
        const all = Pipewire.nodes ? Pipewire.nodes.values : [];
        // PwNodeType.AudioSink/AudioSource son combinaciones (Audio|Sink,
        // Audio|Source): se comparan los bits sueltos para que un nodo
        // duplex aparezca en las dos listas y un vídeo no aparezca en ninguna.
        const flag = sinks ? PwNodeType.Sink : PwNodeType.Source;
        return all.filter(function(node) {
            if (node.isStream)
                return false;
            if (String(node.name).endsWith(".monitor"))
                return false;
            if ((node.type & PwNodeType.Audio) === 0)
                return false;
            return (node.type & flag) !== 0;
        });
    }

    function sortedNodes(nodes, defaultNode) {
        const copy = nodes.slice();
        const defaultName = defaultNode ? defaultNode.name : "";
        copy.sort(function(a, b) {
            const aFirst = a.name === defaultName ? 0 : 1;
            const bFirst = b.name === defaultName ? 0 : 1;
            if (aFirst !== bFirst)
                return aFirst - bFirst;
            return String(a.description || a.name)
                .localeCompare(String(b.description || b.name));
        });
        return copy;
    }

    // ── Radios ────────────────────────────────────────────────────────
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var devices: Networking.devices
        ? Networking.devices.values : []
    readonly property var wifiDevice: {
        for (let i = 0; i < root.devices.length; ++i) {
            if (root.devices[i].type === DeviceType.Wifi)
                return root.devices[i];
        }
        return null;
    }
    readonly property bool hasWifi: root.wifiDevice !== null
    readonly property bool hasBluetooth: !!root.adapter
    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property bool bluetoothOn: root.adapter
        ? root.adapter.enabled : false
    readonly property bool airplaneActive: !root.wifiOn && !root.bluetoothOn

    readonly property string wifiNetwork: {
        if (!root.wifiDevice)
            return "";
        const networks = root.wifiDevice.networks
            ? root.wifiDevice.networks.values : [];
        for (let i = 0; i < networks.length; ++i) {
            if (networks[i].connected)
                return WifiNetworks.connectedName(networks[i]);
        }
        return "";
    }

    // La conexión por cable, para cuando no hay WiFi.
    readonly property var wiredDevice: {
        for (let i = 0; i < root.devices.length; ++i) {
            if (root.devices[i].type === DeviceType.Wired)
                return root.devices[i];
        }
        return null;
    }
    readonly property bool hasWired: root.wiredDevice !== null
    readonly property bool wiredConnected: root.wiredDevice
        ? root.wiredDevice.connected : false
    readonly property var wiredNetwork: {
        if (!root.wiredDevice || !root.wiredDevice.networks)
            return null;
        const networks = root.wiredDevice.networks.values;
        return networks.length > 0 ? networks[0] : null;
    }

    // Las redes WiFi que ve el dispositivo.
    readonly property var wifiNetworks: {
        if (!root.wifiDevice || !root.wifiDevice.networks)
            return [];
        return root.wifiDevice.networks.values;
    }

    readonly property int bluetoothCount: {
        if (!root.adapter || !root.adapter.devices)
            return 0;
        const values = root.adapter.devices.values;
        let count = 0;
        for (let i = 0; i < values.length; ++i) {
            if (values[i].connected)
                count += 1;
        }
        return count;
    }

    // El dispositivo conectado: lo que muestra la tile con su icono y su
    // batería.
    readonly property var bluetoothDevice: {
        if (!root.adapter || !root.adapter.devices)
            return null;
        const values = root.adapter.devices.values;
        for (let i = 0; i < values.length; ++i) {
            if (values[i].connected)
                return values[i];
        }
        return null;
    }

    // Emparejados primero: son los que se vuelven a conectar solos.
    readonly property var bluetoothDevices: {
        if (!root.adapter || !root.adapter.devices)
            return [];
        const values = root.adapter.devices.values;
        const paired = [];
        const others = [];
        for (let i = 0; i < values.length; ++i) {
            if (values[i].bonded || values[i].paired)
                paired.push(values[i]);
            else
                others.push(values[i]);
        }
        return paired.concat(others);
    }

    readonly property bool bluetoothDiscovering: root.adapter
        ? root.adapter.discovering : false

    // ── Estado global ─────────────────────────────────────────────────
    readonly property bool keepAwake: root.quickState
        ? root.quickState.keepAwake : false
    readonly property bool doNotDisturb: root.quickState
        ? root.quickState.doNotDisturb : false

    // ── Brillo (CLI) ──────────────────────────────────────────────────
    property bool brightnessAvailable: false
    property real brightnessPercent: 0
    property real brightnessPending: 0

    // ── Perfil de energía (CLI) ───────────────────────────────────────
    property string powerProfile: ""
    property var powerChoices: []

    // ── Grabación (CLI) ───────────────────────────────────────────────
    property bool recording: false
    property string recordPath: ""
    // Opciones de captura: las guarda el CLI, el panel sólo las pinta.
    property var recordOptions: ({
        resolution: "native",
        fps: "60",
        cursor: "yes",
        codec: "h264",
        audio: "system"
    })
    property bool recordOptionsOpen: false
    property bool recordAvailable: false

    // Último mensaje de la última acción.
    property string statusMessage: ""
    property bool statusIsError: false

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    ProfileService {
        id: profile
    }

    // Los nodos de audio se quedan vivos mientras el panel está montado: sin
    // seguimiento, Pipewire puede soltar el nodo y el valor deja de llegar.
    PwObjectTracker {
        objects: root.sink ? [root.sink] : []
    }

    PwObjectTracker {
        objects: root.source ? [root.source] : []
    }

    function setStatus(message, isError) {
        root.statusMessage = String(message || "");
        root.statusIsError = isError === true;
    }

    function toggleWifi() {
        Networking.wifiEnabled = !Networking.wifiEnabled;
    }

    // ── Red ───────────────────────────────────────────────────────────
    // El tile de red muestra el WiFi si lo hay; si no, la conexión por
    // cable, que se enciende y se apaga.
    function networkTitle() {
        return root.hasWifi ? "WiFi" : "Red";
    }

    function networkSubtitle() {
        if (root.hasWifi) {
            if (!root.wifiOn)
                return "";
            return root.wifiNetwork.length > 0 ? root.wifiNetwork : "Sin red";
        }
        if (!root.hasWired)
            return "";
        return root.wiredConnected ? "Conectado" : "Sin conexión";
    }

    function networkIcon() {
        if (root.hasWifi) {
            return IconResolver.firstOf([
                "network-wireless-connected", "network-wireless"
            ]);
        }
        return IconResolver.firstOf([
            "network-wired", "network-workgroup"
        ]);
    }

    function networkActive() {
        return root.hasWifi ? root.wifiOn : root.wiredConnected;
    }

    // Encender o apagar la conexión por cable.
    function toggleWired() {
        if (!root.wiredDevice)
            return;
        if (root.wiredConnected) {
            root.wiredDevice.disconnect();
            return;
        }
        if (root.wiredNetwork)
            root.wiredNetwork.connect();
    }

    // El tile de red: su radio si hay WiFi, si no la conexión por cable.
    function toggleNetworkTile() {
        if (root.hasWifi) {
            root.toggleWifi();
            return;
        }
        root.toggleWired();
    }

    // Conectar o desconectar una red WiFi.
    function toggleNetwork(network) {
        if (!network)
            return;
        if (network.connected) {
            if (root.wifiDevice)
                root.wifiDevice.disconnect();
            return;
        }
        network.connect();
    }

    // ── Estilo ────────────────────────────────────────────────────────
    // Cambiar de estilo con un toque: al siguiente disponible.
    function cycleStyle() {
        ThemeStyle.setAutoStyle(false);
        ThemeStyle.setStyle(StyleCycle.next(ThemeStyle.style, ThemeStyle.styles));
    }

    function toggleBluetooth() {
        if (!root.adapter)
            return;
        root.adapter.enabled = !root.adapter.enabled;
    }

    function bluetoothSubtitle() {
        // Sin radio o apagada no dice nada: lo dice el color del chip.
        if (!root.hasBluetooth || !root.bluetoothOn)
            return "";
        if (root.bluetoothDevice) {
            const name = BluetoothDevice.deviceName(root.bluetoothDevice);
            const battery = BluetoothDevice.batteryText(root.bluetoothDevice);
            if (name.length === 0)
                return "Conectado";
            return battery.length > 0 ? name + " · " + battery : name;
        }
        if (root.bluetoothCount === 1)
            return "1 dispositivo";
        return root.bluetoothCount + " dispositivos";
    }

    function bluetoothDeviceIcon() {
        if (!root.bluetoothDevice)
            return "";
        const names = BluetoothDevice.iconNames(root.bluetoothDevice);
        return names.length > 0 ? IconResolver.firstOf(names) : "";
    }

    // Conectar o desconectar: el estado del dispositivo manda.
    function toggleBluetoothDevice(device) {
        if (!device)
            return;
        if (device.connected)
            device.disconnect();
        else
            device.connect();
    }

    function scanBluetooth() {
        if (!root.adapter || root.adapter.discovering)
            return;
        root.adapter.discovering = true;
    }

    function toggleAirplane() {
        const turnOff = root.wifiOn || root.bluetoothOn;
        Networking.wifiEnabled = !turnOff;
        if (root.adapter)
            root.adapter.enabled = !turnOff;
    }

    function toggleKeepAwake() {
        if (!root.quickState)
            return;
        root.quickState.keepAwake = !root.quickState.keepAwake;
    }

    function toggleDoNotDisturb() {
        if (!root.quickState)
            return;
        root.quickState.doNotDisturb = !root.quickState.doNotDisturb;
    }

    function cyclePowerProfile() {
        if (root.powerChoices.length === 0)
            return;
        let index = root.powerChoices.indexOf(root.powerProfile);
        if (index < 0)
            index = 0;
        const next = root.powerChoices[
            (index + 1) % root.powerChoices.length
        ];
        root.powerProfile = next;
        Quickshell.execDetached(["caparazon-wm", "power-profile", "--set", next]);
        profileRefresh.restart();
    }

    function applyBrightness(percent) {
        if (!root.brightnessAvailable)
            return;
        const value = Math.max(0, Math.min(100, Math.round(percent)));
        brightnessSet.command = [
            "caparazon-wm", "brightness", "--set", String(value)
        ];
        brightnessSet.running = true;
    }

    function takeScreenshot() {
        screenshot.running = true;
    }

    function toggleRecording() {
        recordToggle.command = [
            "caparazon-wm", "record", root.recording ? "stop" : "start"
        ];
        recordToggle.running = true;
    }

    // ── Opciones de grabación ──────────────────────────────────────────

    function setRecordOption(key, value) {
        recordSet.command = ["caparazon-wm", "record", "set", key, value];
        recordSet.running = true;
    }

    function applyRecordSettings(payload) {
        if (!payload || typeof payload !== "object")
            return;
        root.recordAvailable = payload.available === true;
        const options = {};
        for (const key of ["resolution", "fps", "cursor", "codec", "audio"]) {
            if (typeof payload[key] === "string")
                options[key] = payload[key];
        }
        if (Object.keys(options).length > 0)
            root.recordOptions = options;
    }

    function applyBrightnessState(payload) {
        if (!payload || typeof payload !== "object")
            return;
        root.brightnessAvailable = payload.available === true;
        // Una lectura anterior a la última escritura devolvería el valor
        // viejo y el asa daría un salto atrás: se ignora mientras se
        // arrastra o hay una escritura pendiente. La lectura posterior a la
        // escritura final sí confirma el valor (o lo revierte si el monitor
        // lo rechaza).
        if (typeof payload.percent === "number" && !isNaN(payload.percent)
                && !brightnessSlider.dragging && !brightnessSet.running
                && !brightnessDebounce.running)
            root.brightnessPercent = payload.percent;
        if (!root.brightnessAvailable && payload.error)
            root.setStatus(String(payload.error), true);
    }

    // En la tile pequeña no cabe el texto con los kelvin: se queda con el
    // nivel. Apagada no dice nada: lo dice el color del chip.
    function nightLightShortState() {
        switch (root.nightLightLevel) {
        case "soft":
            return "Suave";
        case "medium":
            return "Media";
        case "strong":
            return "Fuerte";
        default:
            return "";
        }
    }

    function cycleNightLight() {
        if (!root.nightLightAvailable)
            return;
        const index = root.nightLightChoices.indexOf(root.nightLightLevel);
        const next = index < 0
            ? "soft"
            : root.nightLightChoices[(index + 1) % root.nightLightChoices.length];
        root.nightLightLevel = next;
        root.nightLightPending = next;
        // Un proceso vivo no reinicia con setCommand: si ya hay uno en marcha,
        // el nivel espera a que termine (se aplica el último).
        if (!nightLightSet.running)
            root.applyNightLight(next);
    }

    function applyNightLight(level) {
        root.nightLightPending = "";
        nightLightSet.command = level === "off"
            ? ["caparazon-wm", "nightlight", "--off"]
            : ["caparazon-wm", "nightlight", "--level", level];
        nightLightSet.running = true;
    }

    function applyNightLightState(payload) {
        if (!payload || typeof payload !== "object")
            return;
        root.nightLightAvailable = payload.available === true;
        // Mientras hay un nivel en camino, el que se ve es ese: el poll no
        // debe devolver la tile al nivel anterior.
        if (typeof payload.level === "string" && payload.level.length > 0
                && root.nightLightPending === "" && !nightLightSet.running)
            root.nightLightLevel = payload.level;
        if (!root.nightLightAvailable && payload.error)
            root.setStatus(String(payload.error), true);
    }

    function applyPowerProfileState(payload) {
        if (!payload || typeof payload !== "object")
            return;
        if (Array.isArray(payload.choices))
            root.powerChoices = payload.choices;
        if (typeof payload.profile === "string" && payload.profile.length > 0)
            root.powerProfile = payload.profile;
    }

    // ── Lecturas por CLI ──────────────────────────────────────────────
    Process {
        id: brightnessQuery
        command: ["caparazon-wm", "brightness"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                if (raw.length === 0)
                    return;
                try {
                    root.applyBrightnessState(JSON.parse(raw));
                } catch (e) {
                    root.setStatus("No se pudo leer el brillo", true);
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message.length > 0)
                    root.setStatus(message, true);
            }
        }
    }

    Process {
        id: brightnessSet
        onExited: (exitCode) => {
            // Si el monitor rechaza la escritura se vuelve a leer el valor
            // real y el slider vuelve a su sitio. El control sigue vivo:
            // un rechazo no significa que el monitor vaya a seguir
            // rechazando.
            if (!brightnessQuery.running)
                brightnessQuery.running = true;
            if (exitCode !== 0)
                root.setStatus("El monitor no aceptó el brillo", true);
        }
    }

    Process {
        id: profileQuery
        command: ["caparazon-wm", "power-profile"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                if (raw.length === 0)
                    return;
                try {
                    root.applyPowerProfileState(JSON.parse(raw));
                } catch (e) {
                    console.log("caparazon: fallo al parsear el perfil energético:", e);
                }
            }
        }
    }

    Process {
        id: screenshot
        command: ["caparazon-wm", "screenshot"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                if (raw.length === 0)
                    return;
                try {
                    const payload = JSON.parse(raw);
                    root.setStatus("Captura guardada: " + String(payload.path || ""), false);
                } catch (e) {
                    root.setStatus("No se pudo guardar la captura", true);
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message.length > 0)
                    root.setStatus(message, true);
            }
        }
    }

    Process {
        id: recordToggle
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                if (raw.length === 0)
                    return;
                try {
                    const payload = JSON.parse(raw);
                    root.recording = payload.recording === true;
                    root.recordPath = String(payload.path || "");
                    root.setStatus(
                        root.recording ? "Grabación en curso" : "Grabación detenida",
                        false);
                } catch (e) {
                    root.setStatus("No se pudo cambiar la grabación", true);
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message.length > 0)
                    root.setStatus(message, true);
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
                    root.recording = payload.recording === true;
                    root.recordPath = String(payload.path || "");
                } catch (e) {
                    root.recording = false;
                }
            }
        }
    }

    Process {
        id: nightLightQuery
        command: ["caparazon-wm", "nightlight"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                if (raw.length === 0)
                    return;
                try {
                    root.applyNightLightState(JSON.parse(raw));
                } catch (e) {
                    // Lectura incompleta: el siguiente ciclo la repite.
                }
            }
        }
        // Si el CLI instalado está obsoleto ("comando desconocido") el panel
        // lo dice en vez de quedarse en silencio sin hacer nada.
        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message.length > 0)
                    root.setStatus(message, true);
            }
        }
    }

    Process {
        id: nightLightSet
        onExited: (exitCode) => {
            // El backend manda: si quedó una pulsación sin aplicar se lanza
            // ahora, y si no, se consulta el estado real de inmediato (el poll
            // tarda un segundo y dejaba la tile anticuada).
            if (exitCode === 0 && root.nightLightPending !== "") {
                root.applyNightLight(root.nightLightPending);
                return;
            }
            root.nightLightPending = "";
            nightLightQuery.running = true;
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message.length > 0)
                    root.setStatus(message, true);
            }
        }
    }

    Process {
        id: recordSettingsQuery
        command: ["caparazon-wm", "record", "settings"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                if (raw.length === 0)
                    return;
                try {
                    root.applyRecordSettings(JSON.parse(raw));
                } catch (e) {
                    root.setStatus("No se pudieron leer las opciones de grabación", true);
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message.length > 0)
                    root.setStatus(message, true);
            }
        }
    }

    Process {
        id: recordSet
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                if (raw.length === 0)
                    return;
                try {
                    root.applyRecordSettings(JSON.parse(raw));
                } catch (e) {
                    root.setStatus("No se pudo guardar la opción", true);
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message.length > 0)
                    root.setStatus(message, true);
            }
        }
    }

    Timer {
        id: profileRefresh
        interval: 250
        repeat: true
        onTriggered: {
            // El CLI tarda más que el intervalo: si se reinicia en marcha, el
            // proceso muere a medias y la salida llega truncada.
            if (!profileQuery.running)
                profileQuery.running = true;
        }
    }

    Timer {
        id: recordPoll
        interval: 2000
        repeat: true
        onTriggered: {
            if (root.recording && !recordStatus.running)
                recordStatus.running = true;
        }
    }

    // La luz nocturna se consulta una vez por segundo, sólo con el panel
    // abierto: fuera de él no hay quien mire el tile.
    Timer {
        id: nightLightPoll
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: root.active
        onTriggered: {
            if (!nightLightQuery.running)
                nightLightQuery.running = true;
        }
    }
    // El arrastre emite un evento por píxel: la escritura se agrupa para no
    // lanzar un proceso por cada paso.
    Timer {
        id: brightnessDebounce
        interval: 120
        onTriggered: {
            if (brightnessSet.running) {
                brightnessDebounce.restart();
                return;
            }
            root.applyBrightness(root.brightnessPending);
        }
    }

    // Las lecturas arrancan cuando el panel pasa a estar en pantalla: antes
    // sólo se crearían duplicados por cada monitor.
    onActiveChanged: {
        if (root.active)
            root.refresh();
        else {
            profileRefresh.running = false;
            recordPoll.running = false;
            root.showSinks = false;
            root.showSources = false;
        }
    }

    function refresh() {
        brightnessQuery.running = true;
        profileQuery.running = true;
        recordStatus.running = true;
        profileRefresh.running = true;
        recordPoll.running = true;
        recordSettingsQuery.running = true;
    }

    Component.onCompleted: {
        if (root.active)
            root.refresh();
    }

    // ── Carátula del álbum para el fondo de la tarjeta de perfil ─────
    // El reproductor que está sonando; si ninguno, el primero que haya.
    readonly property var mprisPlayers: Mpris.players && Mpris.players.values
        ? Mpris.players.values : []
    readonly property var albumPlayer: {
        const list = root.mprisPlayers;
        for (let i = 0; i < list.length; ++i) {
            if (list[i].isPlaying)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }
    readonly property list<string> artCandidates: ArtUrls.artCandidates(root.albumPlayer)
    property int artIndex: 0
    readonly property string albumArt: root.artIndex < root.artCandidates.length
        ? root.artCandidates[root.artIndex]
        : ""
    // Si la carátula no carga se pasa a la siguiente; si no hay ninguna, el
    // fondo usa la imagen de perfil.
    function artFailed(url) {
        if (String(url || "") !== root.albumArt)
            return;
        if (root.artIndex < root.artCandidates.length - 1)
            root.artIndex += 1;
    }
    readonly property string cardBackgroundSource: root.albumArt.length > 0
        ? root.albumArt
        : profile.avatarSource

    // Las mini-tiles reparten el ancho de la categoría en cuatro columnas:
    // sin tope fijo, cada una ocupa lo que le toca del espacio completo.
    readonly property real miniTileWidth: (body.width - 3 * 8) / 4

    // Lo que ocupa el submenú antes de la rejilla: la tarjeta de perfil con
    // los sliders y la fila de las tiles grandes.
    readonly property real fixedHeight: headerRow.height + body.spacing + wideTilesRow.height + tileBlock.spacing

    // El mensaje de estado va al final: si está, deja su sitio y el hueco
    // entre bloques.
    readonly property real statusReserve: statusText.visible ? statusText.height + body.spacing : 0

    // El alto libre se reparte entre las dos filas de la rejilla. El mínimo
    // evita que una tile se aplane si el submenú sale muy corto.
    readonly property real miniTileHeight: Math.max(56, Math.floor((scroll.height - root.fixedHeight - miniGrid.spacing - root.statusReserve) / 2))

    // ── Contenido ─────────────────────────────────────────────────────
    Flickable {
        id: scroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: body.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        clip: true

        Column {
            id: body
            width: scroll.width
            spacing: 12

            // ── Usuario a la izquierda, sliders a la derecha ──────────
            Row {
                id: headerRow
                width: parent.width
                spacing: 12

                Rectangle {
                    id: userCard
                    width: 300
                    // La tarjeta ocupa lo mismo que los tres sliders: si el
                    // contenido no cabe, manda el contenido.
                    height: Math.max(
                        slidersColumn.height, userContent.implicitHeight + 24)
                    radius: 28
                    color: Theme.chip

                    // El fondo va en su propio recorte: la imagen lleva un
                    // efecto de capa y, sin recortar, se salía por las
                    // esquinas.
                    ClippingRectangle {
                        anchors.fill: parent
                        radius: 28
                        color: "transparent"

                        // Fondo: la carátula del álbum desenfocada; si no hay
                        // ninguna, la imagen de perfil.
                        Image {
                            id: cardBackground
                            anchors.fill: parent
                            // Sobresale para que el desenfoque no muestre el
                            // borde de la imagen.
                            anchors.margins: -30
                            source: root.cardBackgroundSource
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            smooth: true
                            opacity: 0.95
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                blurEnabled: true
                                blur: 1.0
                                blurMax: 18
                            }
                            onStatusChanged: {
                                if (status === Image.Error)
                                    root.artFailed(source);
                            }
                        }

                        // Oscurecimiento: sólo lo justo para que el texto
                        // se lea sobre la foto sin taparla.
                        Rectangle {
                            anchors.fill: parent
                            color: "#3D000000"
                        }

                        // La onda del audio: por delante del fondo y detrás
                        // del perfil y de la hora. Dentro de este recorte
                        // para que el radio de la tarjeta no la deje
                        // pintada fuera en las esquinas.
                        Spectrum {
                            id: cardWaves
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: parent.height / 2
                            waveStyle: true
                            active: root.active
                            playing: root.albumPlayer
                                ? root.albumPlayer.isPlaying
                                : false
                            opacity: 0.4
                        }
                    }

                    Column {
                        id: userContent
                        anchors.centerIn: parent
                        width: parent.width - 24
                        spacing: 10

                        // Arriba el reloj, en bold; la fecha debajo.
                        Item {
                            id: clockRow
                            width: parent.width
                            height: 42

                            Text {
                                id: clockText
                                anchors.left: parent.left
                                anchors.bottom: parent.bottom
                                text: root.clockLocale.toString(clock.date, "hh:mm AP")
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 34
                                font.weight: Font.Bold
                            }
                        }

                        Text {
                            width: parent.width
                            text: root.clockLocale.toString(clock.date, "dd/MM/yyyy")
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }

                        // Debajo, el avatar grande con el nombre y el saludo.
                        Item {
                            id: userRow
                            width: parent.width
                            height: 64

                            ClippingRectangle {
                                id: avatarBox
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 64
                                height: 64
                                radius: 32
                                color: Theme.m3Primary
                                border.width: 2
                                border.color: Theme.m3OnPrimary

                                Image {
                                    id: avatarImage
                                    anchors.fill: parent
                                    source: profile.avatarSource
                                    fillMode: Image.PreserveAspectCrop
                                    visible: profile.avatarSource.length > 0
                                        && status === Image.Ready
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: profile.avatarSource.length === 0
                                        || avatarImage.status !== Image.Ready
                                    text: (profile.userName || "?").charAt(0).toUpperCase()
                                    color: Theme.m3OnPrimary
                                    font.family: Theme.fontUI
                                    font.pixelSize: 26
                                    font.weight: Font.DemiBold
                                }
                            }

                            Column {
                                anchors.left: avatarBox.right
                                anchors.leftMargin: 12
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    width: parent.width
                                    text: profile.userName
                                    color: Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 16
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: Greeting.greeting(clock.date.getHours())
                                    color: Theme.textDim
                                    font.family: Theme.fontJP
                                    font.pixelSize: 15
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }

                Column {
                    id: slidersColumn
                    width: parent.width - userCard.width - parent.spacing
                    spacing: 8

                    QuickSlider {
                        width: parent.width
                        label: "Volumen"
                        value: root.sinkVolume
                        maximum: 1.5
                        normalMaximum: 1
                        iconSource: IconResolver.firstOf(BarIcons.volumeNames(
                            root.sinkMuted, root.sinkVolume, false))
                        expandable: true
                        expanded: root.showSinks
                        chevronSource: root.chevronIcon
                        onToggled: {
                            root.showSinks = !root.showSinks;
                            root.showSources = false;
                        }
                        onMoved: (value) => {
                            if (root.sink && root.sink.audio)
                                root.sink.audio.volume = value;
                        }
                        onIconActivated: {
                            if (root.sink && root.sink.audio)
                                root.sink.audio.muted = !root.sink.audio.muted;
                        }
                }

                ExpandableBlock {
                    width: parent.width
                    expanded: root.showSinks

                    AudioDeviceMenu {
                        width: parent.width
                        devices: root.sinkNodes
                        defaultName: root.sink ? root.sink.name : ""
                        checkSource: root.checkIcon
                        onSelected: (node) => {
                            Pipewire.preferredDefaultAudioSink = node;
                            root.showSinks = false;
                        }
                    }
                }

                QuickSlider {
                    width: parent.width
                    visible: !!root.source
                    height: visible ? implicitHeight : 0
                    label: "Micrófono"
                    value: root.source && root.source.audio
                        ? root.source.audio.volume : 0
                    maximum: 1
                    normalMaximum: 1
                    iconSource: IconResolver.firstOf(BarIcons.volumeNames(
                        root.source && root.source.audio
                            ? root.source.audio.muted : false,
                        root.source && root.source.audio
                            ? root.source.audio.volume : 0,
                        true))
                    expandable: true
                    expanded: root.showSources
                    chevronSource: root.chevronIcon
                    onToggled: {
                        root.showSources = !root.showSources;
                        root.showSinks = false;
                    }
                    onMoved: (value) => {
                        if (root.source && root.source.audio)
                            root.source.audio.volume = value;
                    }
                    onIconActivated: {
                        if (root.source && root.source.audio)
                            root.source.audio.muted = !root.source.audio.muted;
                    }
                }

                ExpandableBlock {
                    width: parent.width
                    expanded: root.showSources

                    AudioDeviceMenu {
                        width: parent.width
                        devices: root.sourceNodes
                        defaultName: root.source ? root.source.name : ""
                        checkSource: root.checkIcon
                        onSelected: (node) => {
                            Pipewire.preferredDefaultAudioSource = node;
                            root.showSources = false;
                        }
                    }
                }

                QuickSlider {
                    id: brightnessSlider
                    width: parent.width
                    label: "Brillo"
                    available: root.brightnessAvailable
                    unavailableText: "No disponible"
                    value: root.brightnessPercent
                    maximum: 100
                    normalMaximum: 100
                    iconSource: IconResolver.firstOf([
                        "display-brightness", "brightness"
                    ])
                    onMoved: (value) => {
                        // Optimista: el asa ya está donde el puntero, así que
                        // al soltar no tiene que saltar a la lectura vieja.
                        root.brightnessPercent = value;
                        root.brightnessPending = value;
                        brightnessDebounce.restart();
                    }
                }
            }
            }

            // ── Tarjetas ───────────────────────────────────────────────
            Column {
                id: tileBlock
                width: parent.width
                spacing: 8

                // Las tiles con desplegable van arriba, a un tercio del ancho
                // cada una: sus menús salen justo debajo de ellas.
                Row {
                    id: wideTilesRow
                    width: parent.width
                    spacing: 8

                    Column {
                        width: (parent.width - 2 * parent.spacing) / 3
                        spacing: 8

                        QuickTile {
                            width: parent.width
                            available: root.hasBluetooth
                            iconSource: IconResolver.firstOf([
                                "bluetooth-active", "bluetooth"
                            ])
                            title: "Bluetooth"
                            subtitle: root.bluetoothSubtitle()
                            subtitleIconSource: root.bluetoothDeviceIcon()
                            active: root.bluetoothOn
                            expandable: true
                            expanded: root.bluetoothMenuOpen
                            chevronSource: root.chevronIcon
                            onToggled: {
                                root.bluetoothMenuOpen = !root.bluetoothMenuOpen;
                                // Al abrir se escanea: si no, la lista sale vacia
                                // porque BlueZ solo informa de lo que descubre.
                                if (root.bluetoothMenuOpen)
                                    root.scanBluetooth();
                            }
                            onActivated: root.toggleBluetooth()
                        }

                        ExpandableBlock {
                            id: bluetoothMenuBlock
                            width: parent.width
                            expanded: root.bluetoothMenuOpen

                            Column {
                                width: parent.width
                                spacing: 8

                                BluetoothDeviceMenu {
                                    width: parent.width
                                    devices: root.bluetoothDevices
                                    discovering: root.bluetoothDiscovering
                                    checkSource: root.checkIcon
                                    onScanRequested: root.scanBluetooth()
                                    onActivated: (device) => root.toggleBluetoothDevice(device)
                                }
                            }
                        }
                    }

                    // La red: con WiFi, el tile abre el desplegable con las
                    // redes; sin WiFi, enciende y apaga la conexión por cable.
                    Column {
                        width: (parent.width - 2 * parent.spacing) / 3
                        spacing: 8

                        QuickTile {
                            width: parent.width
                            available: root.hasWifi || root.hasWired
                            iconSource: root.networkIcon()
                            title: root.networkTitle()
                            subtitle: root.networkSubtitle()
                            active: root.networkActive()
                            expandable: root.hasWifi
                            expanded: root.networkMenuOpen
                            chevronSource: root.chevronIcon
                            onToggled: root.networkMenuOpen = !root.networkMenuOpen
                            onActivated: root.toggleNetworkTile()
                        }

                        ExpandableBlock {
                            id: networkMenuBlock
                            width: parent.width
                            expanded: root.networkMenuOpen

                            Column {
                                width: parent.width
                                spacing: 8

                                WifiNetworkMenu {
                                    width: parent.width
                                    networks: root.wifiNetworks
                                    checkSource: root.checkIcon
                                    onActivated: (network) => root.toggleNetwork(network)
                                }
                            }
                        }
                    }

                    Column {
                        width: (parent.width - 2 * parent.spacing) / 3
                        spacing: 8

                        QuickTile {
                            width: parent.width
                            iconSource: IconResolver.firstOf(["media-record", "record"])
                            title: "Grabación"
                            subtitle: root.recording ? "Grabando…" : "Iniciar"
                            active: root.recording
                            expandable: true
                            expanded: root.recordOptionsOpen
                            chevronSource: root.chevronIcon
                            onToggled: root.recordOptionsOpen = !root.recordOptionsOpen
                            onActivated: root.toggleRecording()
                        }

                        ExpandableBlock {
                            id: recordOptionsBlock
                            width: parent.width
                            expanded: root.recordOptionsOpen

                            Column {
                                width: parent.width
                                spacing: 8

                                Text {
                                    width: parent.width
                                    text: "Opciones de grabación"
                                    color: Theme.textDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: 11
                                }

                                // Sin GPU Screen Recorder el bloque se atenúa y no responde.
                                Item {
                                    width: parent.width
                                    height: recordOptionRows.implicitHeight

                                    opacity: root.recordAvailable ? 1 : 0.5

                                    Column {
                                        id: recordOptionRows
                                        width: parent.width
                                        spacing: 8

                                        Text {
                                            width: parent.width
                                            text: "Resolución"
                                            color: Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                        }

                                        SegmentedChoice {
                                            width: parent.width
                                            options: [
                                                { key: "native", label: "Nativa" },
                                                { key: "1080p", label: "1080p" },
                                                { key: "720p", label: "720p" }
                                            ]
                                            value: root.recordOptions.resolution
                                            onPicked: (key) => root.setRecordOption("resolution", key)
                                        }

                                        Text {
                                            width: parent.width
                                            text: "Fotogramas por segundo"
                                            color: Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                        }

                                        SegmentedChoice {
                                            width: parent.width
                                            options: [
                                                { key: "30", label: "30" },
                                                { key: "60", label: "60" }
                                            ]
                                            value: root.recordOptions.fps
                                            onPicked: (key) => root.setRecordOption("fps", key)
                                        }

                                        ToggleRow {
                                            width: parent.width
                                            label: "Capturar el cursor"
                                            value: root.recordOptions.cursor === "yes"
                                            onToggled: root.setRecordOption("cursor",
                                                root.recordOptions.cursor === "yes" ? "no" : "yes")
                                        }

                                        Text {
                                            width: parent.width
                                            text: "Códec"
                                            color: Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                        }

                                        SegmentedChoice {
                                            width: parent.width
                                            options: [
                                                { key: "h264", label: "H.264" },
                                                { key: "hevc", label: "HEVC" },
                                                { key: "vp9", label: "VP9" },
                                                { key: "av1", label: "AV1" }
                                            ]
                                            value: root.recordOptions.codec
                                            onPicked: (key) => root.setRecordOption("codec", key)
                                        }

                                        Text {
                                            width: parent.width
                                            text: "Audio"
                                            color: Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                        }

                                        SegmentedChoice {
                                            width: parent.width
                                            options: [
                                                { key: "system", label: "Sistema" },
                                                { key: "microphone", label: "Micrófono" },
                                                { key: "none", label: "Sin audio" }
                                            ]
                                            value: root.recordOptions.audio
                                            onPicked: (key) => root.setRecordOption("audio", key)
                                        }
                                    }

                                    // Se traga los clics cuando no hay grabador: sin él las
                                    // opciones se ven, pero no hacen nada.
                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: !root.recordAvailable
                                        cursorShape: Qt.ArrowCursor
                                    }
                                }
                            }
                        }
                    }
                }

                // Y debajo las pequeñas, en cuatro columnas que reparten el
                // mismo ancho que la tarjeta y los sliders de arriba.
                Grid {
                    id: miniGrid
                    columns: 4
                    spacing: 8

                    QuickMiniTile {
                        width: root.miniTileWidth
                        height: root.miniTileHeight
                        iconSource: IconResolver.firstOf([
                            "preferences-desktop-theme", "applications-graphics"
                        ])
                        title: "Estilo"
                        stateText: StyleCycle.label(ThemeStyle.style)
                        onActivated: root.cycleStyle()
                    }

                    QuickMiniTile {
                        width: root.miniTileWidth
                        height: root.miniTileHeight
                        available: root.powerChoices.length > 0
                        iconSource: IconResolver.firstOf(
                            BarIcons.powerProfileNames(root.powerProfile))
                        title: "Energía"
                        stateText: root.powerProfile
                        active: root.powerProfile === "performance"
                        onActivated: root.cyclePowerProfile()
                    }

                    QuickMiniTile {
                        width: root.miniTileWidth
                        height: root.miniTileHeight
                        available: root.hasWifi || root.hasBluetooth
                        iconSource: IconResolver.firstOf([
                            "airplane-mode", "network-offline"
                        ])
                        title: "Modo avión"
                        active: root.airplaneActive
                        onActivated: root.toggleAirplane()
                    }

                    QuickMiniTile {
                        width: root.miniTileWidth
                        height: root.miniTileHeight
                        iconSource: IconResolver.firstOf([
                            "preferences-desktop-screensaver", "video-keep-on"
                        ])
                        title: "Despierto"
                            active: root.keepAwake
                        onActivated: root.toggleKeepAwake()
                    }

                    QuickMiniTile {
                        width: root.miniTileWidth
                        height: root.miniTileHeight
                        iconSource: IconResolver.firstOf(BarIcons.nightLightNames())
                        title: "Luz nocturna"
                        stateText: root.nightLightShortState()
                        available: root.nightLightAvailable
                        active: root.nightLightLevel === "soft"
                            || root.nightLightLevel === "medium"
                            || root.nightLightLevel === "strong"
                        onActivated: root.cycleNightLight()
                    }

                    QuickMiniTile {
                        width: root.miniTileWidth
                        height: root.miniTileHeight
                        iconSource: IconResolver.firstOf([
                            "notification-disabled", "do-not-disturb"
                        ])
                        title: "No molestar"
                            active: root.doNotDisturb
                        onActivated: root.toggleDoNotDisturb()
                    }

                    QuickMiniTile {
                        width: root.miniTileWidth
                        height: root.miniTileHeight
                        iconSource: IconResolver.firstOf([
                            "applets-screenshooter", "camera-photo"
                        ])
                        title: "Captura"
                        onActivated: root.takeScreenshot()
                    }

                    QuickMiniTile {
                        width: root.miniTileWidth
                        height: root.miniTileHeight
                        iconSource: IconResolver.firstOf([
                            "system-shutdown", "preferences-system-power"
                        ])
                        title: "Sesión"
                        onActivated: root.powerRequested()
                    }

                }
            }

            Text {
                id: statusText
                width: parent.width
                visible: root.statusMessage.length > 0
                text: root.statusMessage
                color: root.statusIsError ? Theme.m3Error : Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 11
                wrapMode: Text.WordWrap
            }
        }
    }
}

pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Dónde vive la shell: qué monitores llevan barra y dock, y en qué borde
// de la pantalla se anclan ("barra arriba/abajo", "dock abajo/arriba").
// Todo se guarda en ~/.config/caparazon/display.json.
//
// El monitor principal lo resuelve caparazon-wm (misma prioridad KDE que
// Plasma), no el primero de la lista.
Item {
    id: root
    visible: false

    property bool barOnPrimary: true
    property bool barOnSecondary: true
    property bool dockOnPrimary: true
    property bool dockOnSecondary: true
    // Borde de la pantalla donde se ancla cada elemento. La barra nace
    // pegada al borde: "top" (curva cóncava arriba) o "bottom" (espejada).
    // El dock admite además "left" y "right" (columna vertical).
    property string barPosition: "top"
    property string dockPosition: "bottom"
    // Barra anclada (siempre visible y reservando franja) o dinámica
    // (oculta hasta que el ratón toca el borde), como el dock.
    property bool barAnchored: true

    // ── Estilos visuales de la shell ─────────────────────────────────────
    // Forma del caparazón:
    // - "borde": Caparazón Borde. Conserva la silueta actual (labio cóncavo
    //   en el filo) con el borde de énfasis en barra, dock y tarjetas.
    // - "liso": Caparazón Liso. Misma silueta sin el borde de énfasis.
    // - "capsula-borde": Cápsula Borde. Barra y dock pasan a un rectángulo
    //   redondeado común, con el borde de énfasis; menús y tarjetas
    //   conservan su forma actual.
    // - "capsula-liso": Cápsula Liso. La misma cápsula sin borde.
    // Los estilos de forma se combinan con cualquier paleta de ThemeStyle.
    property string shellStyle: "borde"
    readonly property bool shellCapsule: root.shellStyle === "capsula-borde"
        || root.shellStyle === "capsula-liso"
    readonly property bool shellAccentBorder: root.shellStyle === "borde"
        || root.shellStyle === "capsula-borde"

    // Cápsula: cada pieza decide si toca el filo elegido o flota con un
    // aire respecto a él. El resto de estilos las pega siempre al borde.
    property bool barAttachedToEdge: true
    property bool dockAttachedToEdge: true
    // Aire (px) de la pieza suelta del filo. Theme.floatingGap (10) es el
    // valor por defecto; las opciones viven aquí porque ShellLayout valida
    // y persiste la elección. Sólo aplica con formas Cápsula.
    readonly property var floatingGapOptions: [5, 10, 15]
    property int barFloatingGap: 10
    property int dockFloatingGap: 10

    // Tintado de los iconos de apps en el dock y en el menú de apps.
    property bool dockIconTint: true
    property bool appMenuIconTint: false

    // ── Modo Marea ───────────────────────────────────────────────────────
    // Barra arriba a todo el ancho, anclada (nunca dinámica) y el
    // visualizador Marea como fondo de la barra. El dock sigue siendo del
    // usuario: puede ir a cualquier borde menos al de la barra (arriba).
    // Guarda las posiciones y anchos previos para restaurarlos al
    // desactivarlo; todo se persiste en display.json para que sobreviva a
    // un reinicio de la shell.
    property bool mareaActive: false
    // Efecto visual de la ola de Modo Marea, con nombres del estilo del
    // resto de visualizadores: "ola" (degradado vertical de siempre),
    // "bajamar" (mismo degradado arrancando más abajo), "orilla" (relleno
    // plano con borde de énfasis), "halo" (orilla con halo suave),
    // "bicolor" (degradado de acento primario a terciario), "pulso"
    // (orilla que late con los golpes) y "rompeolas" (barra recta sólida
    // con Oleaje en el espacio restante).
    property string mareaEffect: "ola"
    property string savedBarPosition: "top"
    property string savedDockPosition: "bottom"
    property real savedBarWidth: 0.88
    // Ancho normal de la barra como fracción del monitor; el Modo Marea lo
    // guarda y lo restaura al salir.
    property real barWidth: 0.88
    // Mientras true, barra y dock se repliegan antes de cambiar de borde;
    // así el salto no se ve y el cambio se siente como una transición.
    property bool mareaSwitching: false
    property bool pendingMareaActive: false

    // Posiciones y ancho efectivos que consumen Bar.qml y Dock.qml.
    readonly property string effectiveBarPosition:
        root.mareaActive ? "top" : root.barPosition
    // En Modo Marea el dock conserva su borde, salvo que estuviera arriba
    // (la barra vive ahí): en ese caso se queda abajo. El borde superior
    // no se puede elegir mientras dura el modo.
    readonly property string effectiveDockPosition:
        root.mareaActive && root.dockPosition === "top"
            ? "bottom"
            : root.dockPosition
    // El Modo Marea exige la barra anclada: una barra dinámica se
    // escondería y el visualizador quedaría huérfano. La preferencia del
    // usuario no se toca; al salir del modo se restaura.
    readonly property bool effectiveBarAnchored:
        root.mareaActive ? true : root.barAnchored
    // En Modo Marea la barra ocupa todo el ancho del monitor; al salir
    // vuelve a su fracción guardada.
    readonly property real effectiveBarWidth:
        root.mareaActive ? 1.0 : root.barWidth
    // Estado visible del interruptor: refleja el destino durante la
    // transición para que el chip responda al instante.
    readonly property bool mareaOn: root.mareaSwitching
        ? root.pendingMareaActive : root.mareaActive

    function validEdge(value) {
        return value === "top" || value === "bottom"
            || value === "left" || value === "right";
    }

    function validShellStyle(value) {
        return value === "borde" || value === "liso"
            || value === "capsula-borde" || value === "capsula-liso";
    }

    function setShellStyle(value) {
        if (!root.validShellStyle(value))
            return;
        if (root.shellStyle === value)
            return;
        root.shellStyle = value;
    }

    function setBarAttachedToEdge(value) {
        const wanted = value === true;
        if (root.barAttachedToEdge === wanted)
            return;
        root.barAttachedToEdge = wanted;
    }

    function setDockAttachedToEdge(value) {
        const wanted = value === true;
        if (root.dockAttachedToEdge === wanted)
            return;
        root.dockAttachedToEdge = wanted;
    }

    function validFloatingGap(value) {
        return root.floatingGapOptions.indexOf(value) !== -1;
    }

    function setBarFloatingGap(value) {
        const gap = root.validFloatingGap(value) ? value : 10;
        if (root.barFloatingGap === gap)
            return;
        root.barFloatingGap = gap;
    }

    function setDockFloatingGap(value) {
        const gap = root.validFloatingGap(value) ? value : 10;
        if (root.dockFloatingGap === gap)
            return;
        root.dockFloatingGap = gap;
    }

    function setDockIconTint(value) {
        const wanted = value === true;
        if (root.dockIconTint === wanted)
            return;
        root.dockIconTint = wanted;
    }

    function setAppMenuIconTint(value) {
        const wanted = value === true;
        if (root.appMenuIconTint === wanted)
            return;
        root.appMenuIconTint = wanted;
    }

    function validMareaEffect(value) {
        return value === "ola" || value === "bajamar"
            || value === "orilla" || value === "bicolor"
            || value === "pulso" || value === "halo"
            || value === "rompeolas";
    }

    // display.json antiguo guardaba "actual"/"bajo"/"borde": se traducen a
    // los nombres nuevos sin perder la elección del usuario.
    function canonicalMareaEffect(value) {
        if (root.validMareaEffect(value))
            return value;
        if (value === "bajo")
            return "bajamar";
        if (value === "borde")
            return "orilla";
        return "ola";
    }

    function setMareaEffect(value) {
        if (!root.validMareaEffect(value))
            return;
        if (root.mareaEffect === value)
            return;
        root.mareaEffect = value;
    }

    function setMareaActive(value) {
        const target = value === true;
        if (target === root.mareaOn)
            return;
        root.pendingMareaActive = target;
        root.mareaSwitching = true;
        mareaApply.restart();
    }

    function toggleMarea() {
        root.setMareaActive(!root.mareaOn);
    }

    function applyMareaSwitch() {
        if (root.pendingMareaActive) {
            root.savedBarPosition = root.barPosition;
            root.savedDockPosition = root.dockPosition;
            root.savedBarWidth = root.barWidth;
        } else {
            // Restaura las posiciones y el ancho previos a la entrada.
            root.syncing = true;
            root.barPosition = root.savedBarPosition;
            root.dockPosition = root.savedDockPosition;
            root.syncing = false;
            root.barWidth = root.savedBarWidth;
        }
        root.mareaActive = root.pendingMareaActive;
        root.mareaSwitching = false;
    }

    Timer {
        id: mareaApply
        interval: 240
        repeat: false
        onTriggered: root.applyMareaSwitch()
    }
    property bool loaded: false
    property bool syncing: false

    // Conector principal según KDE; vacío hasta la primera consulta.
    property string primaryName: ""

    readonly property string configDir: Quickshell.env("HOME") + "/.config/caparazon"
    readonly property string configPath: root.configDir + "/display.json"

    readonly property var screens: Quickshell.screens

    readonly property var primaryScreen: {
        const list = root.screens;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].name === root.primaryName)
                return list[i];
        }
        // Sin respuesta de primary-output todavía: la primera pantalla.
        return list.length > 0 ? list[0] : null;
    }

    readonly property bool hasSecondaryScreen: root.screens.length > 1

    // Apagar la barra en el principal sólo se permite si otra pantalla se
    // queda con ella: es la única vía de acceso a los menús. El dock no
    // necesita la salvaguarda (el panel sigue disponible en la barra).
    readonly property bool barPrimaryCanTurnOff:
        root.hasSecondaryScreen && root.barOnSecondary

    function screensFor(onPrimary, onSecondary) {
        const list = root.screens;
        const primary = root.primaryScreen;
        const result = [];
        for (let i = 0; i < list.length; i++) {
            const screen = list[i];
            if (!screen)
                continue;
            const isPrimary = primary !== null && screen.name === primary.name;
            if (isPrimary ? onPrimary : onSecondary)
                result.push(screen);
        }
        return result;
    }

    // La barra no se destruye en las pantallas donde está apagada: se oculta
    // (la ventana y sus menús tienen que seguir vivos para el dock y los
    // atajos). Devuelve si debe verse en esa pantalla.
    function barShownFor(screen) {
        if (!screen)
            return false;
        const primary = root.primaryScreen;
        const isPrimary = primary !== null && screen.name === primary.name;
        if (!isPrimary)
            return root.barOnSecondary;
        if (root.barOnPrimary)
            return true;
        // Config a mano sin ninguna barra: se deja en el principal para no
        // perder el acceso al panel.
        return !root.hasSecondaryScreen || !root.barOnSecondary;
    }

    readonly property var dockScreens:
        root.screensFor(root.dockOnPrimary, root.dockOnSecondary)

    function setBarAnchored(value) {
        if (root.barAnchored === value)
            return;
        root.barAnchored = value;
    }

    function setBarOnPrimary(value) {
        if (root.barOnPrimary === value)
            return;
        if (!value && !root.barPrimaryCanTurnOff)
            return;
        root.barOnPrimary = value;
    }

    function setBarOnSecondary(value) {
        if (root.barOnSecondary === value)
            return;
        root.barOnSecondary = value;
    }

    function setDockOnPrimary(value) {
        if (root.dockOnPrimary === value)
            return;
        root.dockOnPrimary = value;
    }

    function setDockOnSecondary(value) {
        if (root.dockOnSecondary === value)
            return;
        root.dockOnSecondary = value;
    }

    // La barra admite los cuatro bordes: dos horizontales y dos verticales.
    function setBarPosition(value) {
        if (value !== "top" && value !== "bottom"
                && value !== "left" && value !== "right")
            return;
        if (root.barPosition === value)
            return;
        root.barPosition = value;
    }

    function setDockPosition(value) {
        if (value !== "top" && value !== "bottom"
                && value !== "left" && value !== "right")
            return;
        // En Modo Marea el borde superior es de la barra: el dock no
        // puede pedirlo hasta salir del modo.
        if (root.mareaActive && value === "top")
            return;
        if (root.dockPosition === value)
            return;
        root.dockPosition = value;
    }

    function refreshPrimary() {
        probe.running = true;
    }

    // Al leer el archivo no se reescribe; al cambiarlo desde el panel sí.
    onBarOnPrimaryChanged: if (!root.syncing) root.save()
    onBarOnSecondaryChanged: if (!root.syncing) root.save()
    onDockOnPrimaryChanged: if (!root.syncing) root.save()
    onDockOnSecondaryChanged: if (!root.syncing) root.save()
    onBarPositionChanged: if (!root.syncing) root.save()
    onBarAnchoredChanged: if (!root.syncing) root.save()
    onDockPositionChanged: if (!root.syncing) root.save()
    onBarWidthChanged: if (!root.syncing) root.save()
    onMareaActiveChanged: if (!root.syncing) root.save()
    onMareaEffectChanged: if (!root.syncing) root.save()
    onShellStyleChanged: if (!root.syncing) root.save()
    onBarAttachedToEdgeChanged: if (!root.syncing) root.save()
    onDockAttachedToEdgeChanged: if (!root.syncing) root.save()
    onBarFloatingGapChanged: if (!root.syncing) root.save()
    onDockFloatingGapChanged: if (!root.syncing) root.save()
    onDockIconTintChanged: if (!root.syncing) root.save()
    onAppMenuIconTintChanged: if (!root.syncing) root.save()

    function save() {
        if (!root.loaded)
            return;
        writer.command = [
            "bash", "-c",
            "printf '%s\\n' \"$1\" > \"$2.tmp\" && mv \"$2.tmp\" \"$2\"",
            "bash",
            "{\"barPrimary\":" + (root.barOnPrimary ? "true" : "false")
                + ",\"barSecondary\":" + (root.barOnSecondary ? "true" : "false")
                + ",\"dockPrimary\":" + (root.dockOnPrimary ? "true" : "false")
                + ",\"dockSecondary\":" + (root.dockOnSecondary ? "true" : "false")
                + ",\"barPosition\":\"" + root.barPosition + "\""
                + ",\"dockPosition\":\"" + root.dockPosition + "\""
                + ",\"barAnchored\":" + (root.barAnchored ? "true" : "false")
                + ",\"barWidth\":" + root.barWidth
                + ",\"mareaActive\":" + (root.mareaActive ? "true" : "false")
                + ",\"mareaEffect\":\"" + root.mareaEffect + "\""
                + ",\"savedBarPosition\":\"" + root.savedBarPosition + "\""
                + ",\"savedDockPosition\":\"" + root.savedDockPosition + "\""
                + ",\"savedBarWidth\":" + root.savedBarWidth
                + ",\"shellStyle\":\"" + root.shellStyle + "\""
                + ",\"barAttachedToEdge\":"
                + (root.barAttachedToEdge ? "true" : "false")
                + ",\"dockAttachedToEdge\":"
                + (root.dockAttachedToEdge ? "true" : "false")
                + ",\"barFloatingGap\":" + root.barFloatingGap
                + ",\"dockFloatingGap\":" + root.dockFloatingGap
                + ",\"dockIconTint\":" + (root.dockIconTint ? "true" : "false")
                + ",\"appMenuIconTint\":" + (root.appMenuIconTint ? "true" : "false")
                + "}",
            root.configPath
        ];
        writer.running = true;
    }

    Component.onCompleted: probe.running = true

    // Otra pantalla conectada o desconectada: se vuelve a preguntar.
    onScreensChanged: if (!probe.running) probe.running = true

    Process {
        id: probe
        command: ["caparazon-wm", "primary-output"]
        stdout: StdioCollector {
            onStreamFinished: {
                const name = text.trim();
                if (name.length > 0)
                    root.primaryName = name;
            }
        }
    }

    Process {
        id: ensureFile
        running: true
        command: [
            "bash", "-c",
            "mkdir -p \"$1\"; [ -f \"$2\" ] || "
                + "printf '%s\\n' '{\"barPrimary\":true,\"barSecondary\":true,"
                + "\"dockPrimary\":true,\"dockSecondary\":true,"
                + "\"barPosition\":\"top\",\"dockPosition\":\"bottom\","
                + "\"barWidth\":0.88,\"mareaActive\":false,"
                + "\"mareaEffect\":\"ola\","
                + "\"savedBarPosition\":\"top\",\"savedDockPosition\":\"bottom\","
                + "\"savedBarWidth\":0.88,\"shellStyle\":\"borde\","
                + "\"barAttachedToEdge\":true,\"dockAttachedToEdge\":true,"
                + "\"barFloatingGap\":10,\"dockFloatingGap\":10,"
                + "\"dockIconTint\":true,\"appMenuIconTint\":false}' > \"$2\"",
            "bash",
            root.configDir,
            root.configPath
        ]
        onExited: file.reload()
    }

    Process {
        id: writer
    }

    FileView {
        id: file
        path: root.configPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: adapter
            property bool barPrimary: true
            property bool barSecondary: true
            property bool dockPrimary: true
            property bool dockSecondary: true
            property string barPosition: "top"
            property string dockPosition: "bottom"
            // false = barra dinámica (se oculta y sale al borde).
            property bool barAnchored: true
            property real barWidth: 0.88
            property bool mareaActive: false
            property string mareaEffect: "ola"
            property string savedBarPosition: "top"
            property string savedDockPosition: "bottom"
            property real savedBarWidth: 0.88
            property string shellStyle: "borde"
            property bool barAttachedToEdge: true
            property bool dockAttachedToEdge: true
            property int barFloatingGap: 10
            property int dockFloatingGap: 10
            property bool dockIconTint: true
            property bool appMenuIconTint: false
        }
    }

    Connections {
        target: file
        function onLoaded() {
            // También se aplica si el archivo cambia desde fuera.
            root.syncing = true;
            root.barOnPrimary = adapter.barPrimary !== false;
            root.barOnSecondary = adapter.barSecondary !== false;
            root.dockOnPrimary = adapter.dockPrimary !== false;
            root.dockOnSecondary = adapter.dockSecondary !== false;
            // Valores desconocidos (archivo editado a mano) caen al borde
            // por defecto en vez de dejar la ventana sin anclaje.
            root.barPosition = adapter.barPosition === "bottom"
                || adapter.barPosition === "left"
                || adapter.barPosition === "right"
                ? adapter.barPosition : "top";
            root.dockPosition = ["top", "left", "right"].indexOf(adapter.dockPosition) >= 0
                ? adapter.dockPosition : "bottom";
            root.barAnchored = adapter.barAnchored !== false;
            root.barWidth = (typeof adapter.barWidth === "number"
                && adapter.barWidth >= 0.4 && adapter.barWidth <= 1.0)
                ? adapter.barWidth : 0.88;
            root.savedBarWidth = (typeof adapter.savedBarWidth === "number"
                && adapter.savedBarWidth >= 0.4 && adapter.savedBarWidth <= 1.0)
                ? adapter.savedBarWidth : 0.88;
            root.savedBarPosition = root.validEdge(adapter.savedBarPosition)
                ? adapter.savedBarPosition : root.barPosition;
            root.savedDockPosition = root.validEdge(adapter.savedDockPosition)
                ? adapter.savedDockPosition : root.dockPosition;
            root.mareaActive = adapter.mareaActive === true;
            root.pendingMareaActive = root.mareaActive;
            root.mareaEffect = root.canonicalMareaEffect(adapter.mareaEffect);
            root.shellStyle = root.validShellStyle(adapter.shellStyle)
                ? adapter.shellStyle : "borde";
            root.barAttachedToEdge = adapter.barAttachedToEdge !== false;
            root.dockAttachedToEdge = adapter.dockAttachedToEdge !== false;
            // Un aire desconocido (archivo editado a mano) cae al default.
            root.barFloatingGap = root.validFloatingGap(adapter.barFloatingGap)
                ? adapter.barFloatingGap : 10;
            root.dockFloatingGap = root.validFloatingGap(adapter.dockFloatingGap)
                ? adapter.dockFloatingGap : 10;
            root.dockIconTint = adapter.dockIconTint !== false;
            root.appMenuIconTint = adapter.appMenuIconTint === true;
            root.syncing = false;
            root.loaded = true;
        }
    }
}

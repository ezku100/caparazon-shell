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
    // Barra dock: la barra absorbe el dock (apps ancladas y abiertas en el
    // centro, música, reloj/avisos y bandeja en extremos). El dock independiente
    // se oculta mientras dura el modo y las preferencias de apps siguen siendo
    // las de dock.json. Vive en display.json con el resto de la disposición.
    property bool barDockActive: false

    function setBarDockActive(value) {
        const wanted = value === true;
        if (root.barDockActive === wanted)
            return;
        root.barDockActive = wanted;
    }

    // Máximo de apps visibles en la tira de la Barra dock (0 = las que
    // quepan). Con límite, el resto vive en el «⋯» y en el scroll de la
    // tira aunque cupieran encogiendo los iconos.
    property int barDockMaxApps: 0
    readonly property var barDockMaxAppsOptions: [0, 8, 10, 12, 15, 18]

    function setBarDockMaxApps(value) {
        const wanted = root.barDockMaxAppsOptions.indexOf(value) >= 0
            ? value : 0;
        if (root.barDockMaxApps === wanted)
            return;
        root.barDockMaxApps = wanted;
    }

    // ── Estilos visuales de la shell ─────────────────────────────────────
    // Forma del caparazón. El filo de énfasis ya no vive en la forma: es un
    // interruptor aparte (apagado por defecto = "liso").
    // - "caparazon": Caparazón. Silueta actual (labio cóncavo en el filo).
    // - "capsula": Cápsula. Barra y dock pasan a un rectángulo redondeado
    //   común; menús y tarjetas conservan su forma actual.
    // - "retro": Retro. Cápsula con las esquinas completamente cuadradas:
    //   barra, dock, menús y todas las tarjetas llevan esquinas rectas
    //   (los anillos de progreso se quedan circulares).
    // - "islas": Islas. Cápsula dividida en capsulitas flotantes por
    //   grupos en barra y dock; menús y submenú sin cambio.
    // - "islas-retro": Islas Retro. Las mismas islas, cuadraditas como
    //   Retro: esquinas rectas en islas, menús y tarjetas.
    // Las formas se combinan con cualquier paleta de ThemeStyle.
    property string shellShape: "caparazon"
    // Filo de énfasis en barra, dock, menú y submenú (interruptor aparte).
    property bool shellBorder: false
    // Grosor del filo (px) y color: acento de la paleta (por defecto) o uno
    // propio elegido con el selector de color.
    readonly property var shellBorderWidths: [1, 1.5, 2, 2.5, 3, 3.5, 4]
    property real shellBorderWidth: 1.5
    // Vacío = sigue el acento de la paleta; si no, un color "#rrggbb".
    property string shellBorderCustomColor: ""

    readonly property bool shellCapsule: root.shellShape === "capsula"
        || root.shellShape === "retro" || root.shellShape === "islas"
        || root.shellShape === "islas-retro"
    readonly property bool shellRetro: root.shellShape === "retro"
        || root.shellShape === "islas-retro"
    readonly property bool shellIslands: root.shellShape === "islas"
        || root.shellShape === "islas-retro"
    // En Liquid Glass el filo de énfasis está prohibido: el cristal ya trae
    // su propio bisel y el trazo de color encima se ve mal. La preferencia
    // se conserva guardada, pero no se pinta ni se puede activar mientras
    // dure el estilo; al salir de Liquid Glass vuelve tal como estaba.
    readonly property bool shellBorderAllowed:
        ThemeStyle.style !== "liquid-glass"
        && ThemeStyle.style !== "comic"
        && ThemeStyle.style !== "vidrio-mamba"
        && ThemeStyle.style !== "tinta-mamba"
        && ThemeStyle.style !== "cristal-anime"
        && ThemeStyle.style !== "mamba-anime"
        && ThemeStyle.style !== "pixel"
        && ThemeStyle.style !== "pixel-mamba"
        && ThemeStyle.style !== "neon"
        && ThemeStyle.style !== "acuarela"
        && ThemeStyle.style !== "acuarela-mamba"
        && ThemeStyle.style !== "crt"
        && ThemeStyle.style !== "tela"
        && ThemeStyle.style !== "tela-mamba"
        && ThemeStyle.style !== "nebula"
        && ThemeStyle.style !== "nebula-mamba"
        && ThemeStyle.style !== "nevada"
        && ThemeStyle.style !== "nevada-mamba"
    readonly property bool shellAccentBorder: root.shellBorder
        && root.shellBorderAllowed

    // Legado: el display.json guardaba forma y filo como un solo estilo
    // ("borde", "capsula-liso", "retro-borde"…). Se parte en forma +
    // interruptor al cargar.
    function legacyShellShape(style) {
        if (style === "borde")
            return "caparazon";
        if (style === "liso")
            return "caparazon";
        if (style === "capsula-borde")
            return "capsula";
        if (style === "capsula-liso")
            return "capsula";
        if (style === "retro-borde")
            return "retro";
        if (style === "retro-liso")
            return "retro";
        return "";
    }

    function legacyShellBorder(style) {
        return style === "borde" || style === "capsula-borde"
            || style === "retro-borde";
    }

    function validShellShape(value) {
        return value === "caparazon" || value === "capsula"
            || value === "retro" || value === "islas"
            || value === "islas-retro";
    }

    function setShellShape(value) {
        if (!root.validShellShape(value))
            return;
        if (root.shellShape === value)
            return;
        root.shellShape = value;
    }

    function setShellBorder(value) {
        const wanted = value === true;
        // En Liquid Glass no se puede encender el filo (ver
        // shellBorderAllowed); apagarlo siempre se permite.
        if (wanted && !root.shellBorderAllowed)
            return;
        if (root.shellBorder === wanted)
            return;
        root.shellBorder = wanted;
    }

    function validShellBorderWidth(value) {
        return root.shellBorderWidths.indexOf(value) !== -1;
    }

    function setShellBorderWidth(value) {
        const width = root.validShellBorderWidth(value) ? value : 1.5;
        if (root.shellBorderWidth === width)
            return;
        root.shellBorderWidth = width;
    }

    function setShellBorderCustomColor(value) {
        // Vacío = seguir el acento. El selector libre valida antes de llamar.
        const color = String(value === undefined ? "" : value);
        if (root.shellBorderCustomColor === color)
            return;
        root.shellBorderCustomColor = color;
    }

    // Radio de las esquinas en el estilo Retro: todo lo que en la shell
    // lleva esquinas redondeadas pasa a rectas (0). El resto de estilos
    // devuelve el valor pedido tal cual. Theme y los widgets lo leen para
    // que un solo estilo cuadre toda la interfaz.
    function retroRadius(value) {
        return root.shellRetro ? 0 : value;
    }

    // Cada pieza decide si toca el filo elegido o flota con un aire
    // respecto a él. Sólo Cápsula y Retro pueden despegarse: Caparazón
    // siempre nace pegada al filo y estas preferencias quedan latentes.
    property bool barAttachedToEdge: true
    property bool dockAttachedToEdge: true
    // Aire (px) de la pieza suelta del filo. Theme.floatingGap (10) es el
    // valor por defecto; las opciones viven aquí porque ShellLayout valida
    // y persiste la elección.
    readonly property var floatingGapOptions: [5, 10, 15, 20]
    property int barFloatingGap: 10
    property int dockFloatingGap: 10

    // Tintado de iconos: los de la barra, los de apps en el dock y los
    // del menú de apps. Los iconos de apps de la bandeja y de la ventana
    // activa nunca se tiñen: conservan su color original.
    property bool barIconTint: true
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
    // Estilo previo a Marea, para restaurarlo al salir si era con shader.
    property string savedStyle: ""
    property string savedDockPosition: "bottom"
    property real savedBarWidth: 0.88
    // Ancho normal de la barra como fracción del monitor; el Modo Marea lo
    // guarda y lo restaura al salir.
    property real barWidth: 0.88

    // "A todo lo ancho": la barra cubre el monitor entero (1.0) o vuelve a
    // su fracción de siempre (0.88). Sólo aplica a la barra horizontal.
    function setBarFullWidth(full) {
        const width = full === true ? 1.0 : 0.88;
        if (root.barWidth === width)
            return;
        root.barWidth = width;
    }

    // Presets de ancho de la barra que se ofrecen junto al interruptor:
    // Automático (0.88), Compacto (0.72) y Completo (1.0, a todo lo ancho).
    readonly property string barWidthPreset: root.barWidth >= 0.999
        ? "full"
        : (root.barWidth <= 0.80 ? "compact" : "auto")

    function setBarWidthPreset(preset) {
        const width = preset === "full" ? 1.0
            : (preset === "compact" ? 0.72 : 0.88);
        if (root.barWidth === width)
            return;
        root.barWidth = width;
    }
    // Aire (px) desde los bordes laterales en modo "a todo lo ancho": 0 =
    // de lado a lado exactamente; 5/10/15/20/30 = un margen mínimo por si
    // no se quiere a todo lo ancho exactamente. En Marea no aplica (por
    // diseño va de lado a lado y transparente).
    readonly property var fullWidthGapOptions: [0, 5, 10, 15, 20, 30]
    property int barFullWidthGap: 0
    readonly property bool barFullWidth: !root.mareaActive
        && root.barWidth >= 0.999

    function validFullWidthGap(value) {
        return root.fullWidthGapOptions.indexOf(value) !== -1;
    }

    function setBarFullWidthGap(value) {
        const gap = root.validFullWidthGap(value) ? value : 0;
        if (root.barFullWidthGap === gap)
            return;
        root.barFullWidthGap = gap;
    }
    // Mientras true, barra y dock se repliegan antes de cambiar de borde;
    // así el salto no se ve y el cambio se siente como una transición.
    property bool mareaSwitching: false
    property bool pendingMareaActive: false
    // Cambio de borde de barra/dock con repliegue, como en Marea: se
    // pliega, se aplica la posicion nueva y se despliega.
    property bool barSwitching: false
    property bool dockSwitching: false
    property string pendingBarPosition: ""
    property string pendingDockPosition: ""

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

    function setBarIconTint(value) {
        const wanted = value === true;
        if (root.barIconTint === wanted)
            return;
        root.barIconTint = wanted;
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
            || value === "rompeolas" || value === "nieve";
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
            // Marea solo admite estilos normales, sin shader: si el
            // activo lleva shader se guarda y se pone su equivalente.
            if (!ThemeStyle.isNormalStyle(ThemeStyle.style)) {
                root.savedStyle = ThemeStyle.style;
                ThemeStyle.setStyle(
                    ThemeStyle.normalEquivalent(ThemeStyle.style));
            } else {
                root.savedStyle = "";
            }
        } else {
            if (root.savedStyle.length > 0) {
                ThemeStyle.setStyle(root.savedStyle);
                root.savedStyle = "";
            }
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

    // Escala de la shell (QT_SCALE_FACTOR, elegida en el panel). Con una
    // escala distinta de 1, Qt/Quickshell desplaza los PopupWindow de las
    // pantallas que no están en el origen: el error es el desplazamiento
    // físico de la pantalla por (1 - escala). En un segundo monitor a
    // x=1920 con escala 0.9 son 192 px: los menús flotantes aparecían
    // unos 20 cm lejos de la barra. Restar esta compensación del rect de
    // ancla lo deja pegado a la barra en cualquier pantalla y posición.
    readonly property real uiScale: {
        const raw = parseFloat(Quickshell.env("QT_SCALE_FACTOR"));
        return isFinite(raw) && raw > 0 ? raw : 1;
    }

    function popupAnchorOffsetX(screen) {
        return screen ? Math.round(screen.x * (1 - root.uiScale)) : 0;
    }

    function popupAnchorOffsetY(screen) {
        return screen ? Math.round(screen.y * (1 - root.uiScale)) : 0;
    }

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

    // Con Barra dock activo el dock independiente desaparece: sus apps viven
    // dentro de la barra. Sin el modo, se respetan los interruptores de dock.
    readonly property var dockScreens: root.barDockActive
        ? []
        : root.screensFor(root.dockOnPrimary, root.dockOnSecondary)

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
        // En Modo Marea la barra y la barra dock viven arriba.
        if (root.mareaActive && value !== "top")
            return;
        if (root.barPosition === value && !root.barSwitching)
            return;
        root.pendingBarPosition = value;
        root.barSwitching = true;
        barApply.restart();
    }

    function setDockPosition(value) {
        if (value !== "top" && value !== "bottom"
                && value !== "left" && value !== "right")
            return;
        // En Modo Marea el borde superior es de la barra: el dock no
        // puede pedirlo hasta salir del modo.
        if (root.mareaActive && value === "top")
            return;
        if (root.dockPosition === value && !root.dockSwitching)
            return;
        root.pendingDockPosition = value;
        root.dockSwitching = true;
        dockApply.restart();
    }

    Timer {
        id: barApply
        interval: 240
        repeat: false
        onTriggered: {
            root.barPosition = root.pendingBarPosition;
            root.barSwitching = false;
        }
    }

    Timer {
        id: dockApply
        interval: 240
        repeat: false
        onTriggered: {
            root.dockPosition = root.pendingDockPosition;
            root.dockSwitching = false;
        }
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
    onBarDockActiveChanged: if (!root.syncing) root.save()
    onBarDockMaxAppsChanged: if (!root.syncing) root.save()
    onDockPositionChanged: if (!root.syncing) root.save()
    onBarWidthChanged: if (!root.syncing) root.save()
    onBarFullWidthGapChanged: if (!root.syncing) root.save()
    onMareaActiveChanged: if (!root.syncing) root.save()
    onMareaEffectChanged: if (!root.syncing) root.save()
    onShellShapeChanged: if (!root.syncing) root.save()
    onShellBorderChanged: if (!root.syncing) root.save()
    onShellBorderWidthChanged: if (!root.syncing) root.save()
    onShellBorderCustomColorChanged: if (!root.syncing) root.save()
    onBarAttachedToEdgeChanged: if (!root.syncing) root.save()
    onDockAttachedToEdgeChanged: if (!root.syncing) root.save()
    onBarFloatingGapChanged: if (!root.syncing) root.save()
    onDockFloatingGapChanged: if (!root.syncing) root.save()
    onBarIconTintChanged: if (!root.syncing) root.save()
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
                + ",\"barDockActive\":" + (root.barDockActive ? "true" : "false")
                + ",\"barDockMaxApps\":" + root.barDockMaxApps
                + ",\"barWidth\":" + root.barWidth
                + ",\"barFullWidthGap\":" + root.barFullWidthGap
                + ",\"mareaActive\":" + (root.mareaActive ? "true" : "false")
                + ",\"mareaEffect\":\"" + root.mareaEffect + "\""
                + ",\"savedBarPosition\":\"" + root.savedBarPosition + "\""
                + ",\"savedDockPosition\":\"" + root.savedDockPosition + "\""
                + ",\"savedBarWidth\":" + root.savedBarWidth
                + ",\"shellShape\":\"" + root.shellShape + "\""
                + ",\"shellBorder\":" + (root.shellBorder ? "true" : "false")
                + ",\"shellBorderWidth\":" + root.shellBorderWidth
                + ",\"shellBorderCustomColor\":\"" + root.shellBorderCustomColor + "\""
                + ",\"barAttachedToEdge\":"
                + (root.barAttachedToEdge ? "true" : "false")
                + ",\"dockAttachedToEdge\":"
                + (root.dockAttachedToEdge ? "true" : "false")
                + ",\"barFloatingGap\":" + root.barFloatingGap
                + ",\"dockFloatingGap\":" + root.dockFloatingGap
                + ",\"barIconTint\":" + (root.barIconTint ? "true" : "false")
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
                + "\"barDockActive\":false,\"barDockMaxApps\":0,"
                + "\"barWidth\":0.88,\"barFullWidthGap\":0,"
                + "\"mareaActive\":false,"
                + "\"mareaEffect\":\"ola\","
                + "\"savedBarPosition\":\"top\",\"savedDockPosition\":\"bottom\","
                + "\"savedBarWidth\":0.88,"
                + "\"shellShape\":\"caparazon\",\"shellBorder\":false,"
                + "\"shellBorderWidth\":1.5,\"shellBorderCustomColor\":\"\","
                + "\"barAttachedToEdge\":true,\"dockAttachedToEdge\":true,"
                + "\"barFloatingGap\":10,\"dockFloatingGap\":10,"
                + "\"barIconTint\":true,\"dockIconTint\":true,\"appMenuIconTint\":false}' > \"$2\"",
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
            property bool barDockActive: false
            property int barDockMaxApps: 0
            property real barWidth: 0.88
            property int barFullWidthGap: 0
            property bool mareaActive: false
            property string mareaEffect: "ola"
            property string savedBarPosition: "top"
            property string savedDockPosition: "bottom"
            property real savedBarWidth: 0.88
            // Legado (forma + filo en una clave); vacío en los archivos
            // nuevos, que llevan shellShape + shellBorder.
            property string shellStyle: ""
            property string shellShape: ""
            property bool shellBorder: false
            property real shellBorderWidth: 1.5
            property string shellBorderCustomColor: ""
            property bool barAttachedToEdge: true
            property bool dockAttachedToEdge: true
            property int barFloatingGap: 10
            property int dockFloatingGap: 10
            property bool barIconTint: true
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
            root.barDockActive = adapter.barDockActive === true;
            root.barDockMaxApps =
                root.barDockMaxAppsOptions.indexOf(adapter.barDockMaxApps) >= 0
                    ? adapter.barDockMaxApps : 0;
            root.barWidth = (typeof adapter.barWidth === "number"
                && adapter.barWidth >= 0.4 && adapter.barWidth <= 1.0)
                ? adapter.barWidth : 0.88;
            root.barFullWidthGap = root.validFullWidthGap(adapter.barFullWidthGap)
                ? adapter.barFullWidthGap : 0;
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
            // Formato nuevo: shellShape + shellBorder. Legado: shellStyle
            // (forma y filo en una sola clave, p.ej. "capsula-borde").
            if (root.validShellShape(adapter.shellShape)) {
                root.shellShape = adapter.shellShape;
                root.shellBorder = adapter.shellBorder === true;
            } else {
                const legacyShape = root.legacyShellShape(adapter.shellStyle);
                if (root.validShellShape(legacyShape)) {
                    root.shellShape = legacyShape;
                    root.shellBorder = root.legacyShellBorder(adapter.shellStyle);
                }
            }
            root.shellBorderWidth = root.validShellBorderWidth(adapter.shellBorderWidth)
                ? adapter.shellBorderWidth : 1.5;
            root.shellBorderCustomColor = typeof adapter.shellBorderCustomColor === "string"
                ? adapter.shellBorderCustomColor : "";
            root.barAttachedToEdge = adapter.barAttachedToEdge !== false;
            root.dockAttachedToEdge = adapter.dockAttachedToEdge !== false;
            // Un aire desconocido (archivo editado a mano) cae al default.
            root.barFloatingGap = root.validFloatingGap(adapter.barFloatingGap)
                ? adapter.barFloatingGap : 10;
            root.dockFloatingGap = root.validFloatingGap(adapter.dockFloatingGap)
                ? adapter.dockFloatingGap : 10;
            root.barIconTint = adapter.barIconTint !== false;
            root.dockIconTint = adapter.dockIconTint !== false;
            root.appMenuIconTint = adapter.appMenuIconTint === true;
            root.syncing = false;
            root.loaded = true;
        }
    }
}

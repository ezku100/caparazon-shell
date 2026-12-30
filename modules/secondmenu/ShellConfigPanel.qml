import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"

/*
  Configs de Caparazón Shell — pestañas de color, estilo, barra/dock y shell.

  La propuesta exterior era una ventana independiente con su propia barra
  lateral. En Caparazón ya existe un rail global para las categorías del
  menú secundario, así que aquí se adapta la parte útil: cuatro pestañas
  superiores (Colores, Estilo, Barra y dock y Shell) con un resumen vivo y
  un tablero que ocupa todo el espacio restante del submenú. Dentro viven
  las paletas con su vista previa real, las formas y el filo de énfasis, la
  vista previa de barra/dock y la escala, actualización y sonidos. Todos los
  controles son discretos (chips, segmentados e interruptores), sin
  deslizadores.

  Se conservan todas las funciones del panel anterior:

  - las veintitrés paletas se generan con accent-theme y el acento de KDE;
    Material usa los roles oscuros tal cual, OLED parte de ellos y sube la
    saturación, Perla usa los roles claros, Ghost parte de Perla con
    superficies blancas puras pero con los acentos de OLED, Mamba Negra
    parte de OLED sin el boost de saturación y Liquid Glass toma los roles
    del wallpaper para teñir su cristal. El panel sólo cambia ThemeStyle;
    MatugenPalette lee la paleta elegida y el resto de la interfaz se
    repinta sola.

  - el modo del dock (dinámico o anclado) vive en la clave "dockPinned" de
    dock.json, el mismo archivo que lee el dock; se parchea con python3 para
    no reescribir la lista de apps ancladas que también vive ahí.

  - el modo día/noche delega en ThemeStyle: activo, el estilo lo elige la
    hora (mañana Perla, tarde Material, noche OLED); manual, se queda el
    elegido a mano. Tocar un estilo mientras está activo lo devuelve a
    manual.

  - la escala sigue usando los mismos pasos discretos. El selector cae
    siempre en uno de ellos y, al elegir, reinicia la shell.

  - la actualización se revisa sola cada hora, pero la tarjeta "Shell"
    permite comprobarla al momento; cuando hay commits pendientes aparece
    el botón para aplicarla.

  Si una paleta no está instalada, su tarjeta queda desactivada con un aviso
  y la paleta activa vuelve a Material para no quedarse sin colores.
*/
Flickable {
    id: root

    clip: true
    contentWidth: width
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    // Formas de la shell. El filo de énfasis ya no forma parte de la forma:
    // es un interruptor aparte (apagado por defecto = liso). Cualquiera se
    // combina con la paleta de color activa.
    readonly property var shellShapeRows: [
        {
            key: "caparazon",
            label: "Caparazón",
            shape: "caparazon"
        },
        {
            key: "islas",
            label: "Islas",
            shape: "islas"
        },
        {
            key: "capsula",
            label: "Cápsula",
            shape: "capsula"
        },
        {
            key: "islas-retro",
            label: "Islas Retro",
            shape: "islas-retro"
        },
        {
            key: "retro",
            label: "Retro",
            shape: "retro"
        }
    ]

    // Grosor del filo de énfasis (px); ShellLayout lo valida al guardar.
    readonly property var shellBorderWidthRows: ShellLayout.shellBorderWidths.map(
        function (width) {
            return { key: String(width), label: String(width) };
        })

    // Color del filo: el acento de la paleta o uno propio (selector libre).
    readonly property var shellBorderRows: [
        { key: "accent", label: "Acento" },
        { key: "custom", label: "Propio" }
    ]

    // Distancias (px) que la pieza suelta del filo puede elegir; las
    // ofrece ShellLayout.floatingGapOptions y valida al guardar.
    readonly property var floatingGapRows: ShellLayout.floatingGapOptions.map(
        function (gap) {
            return { key: String(gap), label: String(gap) + " px" };
        })

    // Aire (px) de "A todo lo ancho": 0 = de lado a lado exactamente;
    // 5/10/15/20/30 = una separación mínima del filo.
    readonly property var fullWidthGapRows: ShellLayout.fullWidthGapOptions.map(
        function (gap) {
            return { key: String(gap), label: String(gap) };
        })

    readonly property var tintRows: [
        {
            key: "bar",
            label: "Barra",
            iconKind: "bar"
        },
        {
            key: "dock",
            label: "Dock",
            iconKind: "dock"
        },
        {
            key: "menu",
            label: "Menú",
            iconKind: "apps"
        }
    ]

    readonly property var styleRows: [
        {
            key: "material",
            label: "Material",
            note: "Material 3, sigue al acento de KDE."
        },
        {
            key: "oled",
            label: "OLED",
            note: "Negro puro con acentos más vivos."
        },
        {
            key: "perla",
            label: "Perla",
            note: "Blanco perla con acentos en tono claro."
        },
        {
            key: "ghost",
            label: "Ghost",
            note: "Base blanca pura con los acentos vivos de OLED."
        },
        {
            key: "mamba-negra",
            label: "Mamba Negra",
            note: "Negro OLED con el acento saturado de Perla."
        },
        {
            key: "liquid-glass",
            label: "Liquid Glass",
            note: "Cristal líquido con los colores del wallpaper."
        },
        {
            key: "comic",
            label: "Cómic",
            note: "Tinta, trama de puntos y sombra dura."
        },
        {
            key: "vidrio-mamba",
            label: "Vidrio Mamba",
            note: "Cristal líquido con el acento saturado de Mamba Negra."
        },
        {
            key: "tinta-mamba",
            label: "Tinta Mamba",
            note: "Cómic con el acento saturado de Mamba Negra."
        },
        {
            key: "cristal-anime",
            label: "Cristal Anime",
            note: "Cristal con luces blancas puras y destellos."
        },
        {
            key: "mamba-anime",
            label: "Mamba Anime",
            note: "Cristal anime con el acento saturado de Mamba Negra."
        },
        {
            key: "neon",
            label: "Neón",
            note: "Cristal con borde luminoso del acento de KDE."
        },
        {
            key: "pixel",
            label: "Pixel 8 Bits",
            note: "Contorno escalonado, bisel y tramado retro."
        },
        {
            key: "pixel-mamba",
            label: "Pixel Mamba",
            note: "Pixel 8 Bits con el acento saturado de Mamba Negra."
        },
        {
            key: "acuarela",
            label: "Tinta Acuarela",
            note: "Lavado de pigmento, grano de papel y tinta."
        },
        {
            key: "acuarela-mamba",
            label: "Acuarela Mamba",
            note: "Tinta Acuarela con el acento saturado de Mamba Negra."
        },
        {
            key: "crt",
            label: "Terminal CRT",
            note: "Fósforo, scanlines y rejilla RGB de tubo."
        },
        {
            key: "tela",
            label: "Tela",
            note: "Tejido acolchado con costura de hilo crema."
        },
        {
            key: "tela-mamba",
            label: "Tela Mamba",
            note: "Tela con el acento saturado de Mamba Negra."
        },
        {
            key: "nebula",
            label: "Nebulosa",
            note: "Gas de colores y estrellas sobre fondo profundo."
        },
        {
            key: "nebula-mamba",
            label: "Nebulosa Mamba",
            note: "Nebulosa con el acento saturado de Mamba Negra."
        },
        {
            key: "nevada",
            label: "Nevada",
            note: "Copos cayendo, escarcha y carámbanos."
        },
        {
            key: "nevada-mamba",
            label: "Nevada Mamba",
            note: "Nevada con el acento saturado de Mamba Negra."
        },
    ]

    readonly property var availablePalettes: {
        const list = [];
        if (materialFile.loaded)
            list.push("material");
        if (oledFile.loaded)
            list.push("oled");
        if (perlaFile.loaded)
            list.push("perla");
        if (ghostFile.loaded)
            list.push("ghost");
        if (mambaNegraFile.loaded)
            list.push("mamba-negra");
        if (liquidGlassFile.loaded)
            list.push("liquid-glass");
        if (comicFile.loaded)
            list.push("comic");
        if (vidrioMambaFile.loaded)
            list.push("vidrio-mamba");
        if (tintaMambaFile.loaded)
            list.push("tinta-mamba");
        if (cristalAnimeFile.loaded)
            list.push("cristal-anime");
        if (mambaAnimeFile.loaded)
            list.push("mamba-anime");
        if (neonFile.loaded)
            list.push("neon");
        if (pixelFile.loaded)
            list.push("pixel");
        if (pixelMambaFile.loaded)
            list.push("pixel-mamba");
        if (acuarelaFile.loaded)
            list.push("acuarela");
        if (acuarelaMambaFile.loaded)
            list.push("acuarela-mamba");
        if (crtFile.loaded)
            list.push("crt");
        if (telaFile.loaded)
            list.push("tela");
        if (telaMambaFile.loaded)
            list.push("tela-mamba");
        if (nebulaFile.loaded)
            list.push("nebula");
        if (nebulaMambaFile.loaded)
            list.push("nebula-mamba");
        if (nevadaFile.loaded)
            list.push("nevada");
        if (nevadaMambaFile.loaded)
            list.push("nevada-mamba");
        return list;
    }

    // Un FileView sin archivo nunca emite loaded: sin el rastro de fallos,
    // una paleta ausente y una que aún carga serían indistinguibles.
    property bool materialFailed: false
    property bool oledFailed: false
    property bool perlaFailed: false
    property bool ghostFailed: false
    property bool mambaNegraFailed: false
    property bool liquidGlassFailed: false
    property bool comicFailed: false
    property bool vidrioMambaFailed: false
    property bool tintaMambaFailed: false
    property bool cristalAnimeFailed: false
    property bool mambaAnimeFailed: false
    property bool neonFailed: false
    property bool pixelFailed: false
    property bool pixelMambaFailed: false
    property bool acuarelaFailed: false
    property bool acuarelaMambaFailed: false
    property bool crtFailed: false
    property bool telaFailed: false
    property bool telaMambaFailed: false
    property bool nebulaFailed: false
    property bool nebulaMambaFailed: false
    property bool nevadaFailed: false
    property bool nevadaMambaFailed: false

    readonly property bool palettesSettled:
        (materialFile.loaded || root.materialFailed)
            && (oledFile.loaded || root.oledFailed)
            && (perlaFile.loaded || root.perlaFailed)
            && (ghostFile.loaded || root.ghostFailed)
            && (mambaNegraFile.loaded || root.mambaNegraFailed)
            && (liquidGlassFile.loaded || root.liquidGlassFailed)
            && (comicFile.loaded || root.comicFailed)
            && (vidrioMambaFile.loaded || root.vidrioMambaFailed)
            && (tintaMambaFile.loaded || root.tintaMambaFailed)
            && (cristalAnimeFile.loaded || root.cristalAnimeFailed)
            && (mambaAnimeFile.loaded || root.mambaAnimeFailed)
            && (neonFile.loaded || root.neonFailed)
            && (pixelFile.loaded || root.pixelFailed)
            && (pixelMambaFile.loaded || root.pixelMambaFailed)
            && (acuarelaFile.loaded || root.acuarelaFailed)
            && (acuarelaMambaFile.loaded || root.acuarelaMambaFailed)
            && (crtFile.loaded || root.crtFailed)
            && (telaFile.loaded || root.telaFailed)
            && (telaMambaFile.loaded || root.telaMambaFailed)
            && (nebulaFile.loaded || root.nebulaFailed)
            && (nebulaMambaFile.loaded || root.nebulaMambaFailed)
            && (nevadaFile.loaded || root.nevadaFailed)
            && (nevadaMambaFile.loaded || root.nevadaMambaFailed)

    // La tarjeta de cada estilo enseña las muestras de su propia paleta. Se
    // resuelve con una función para que el Repeater no se reconstruya cada
    // vez que cambia el acento.
    function previewFor(key) {
        if (key === "oled")
            return oledAdapter;
        if (key === "perla")
            return perlaAdapter;
        if (key === "ghost")
            return ghostAdapter;
        if (key === "mamba-negra")
            return mambaNegraAdapter;
        if (key === "liquid-glass")
            return liquidGlassAdapter;
        if (key === "comic")
            return comicAdapter;
        if (key === "vidrio-mamba")
            return vidrioMambaAdapter;
        if (key === "tinta-mamba")
            return tintaMambaAdapter;
        if (key === "cristal-anime")
            return cristalAnimeAdapter;
        if (key === "mamba-anime")
            return mambaAnimeAdapter;
        if (key === "neon")
            return neonAdapter;
        if (key === "pixel")
            return pixelAdapter;
        if (key === "pixel-mamba")
            return pixelMambaAdapter;
        if (key === "acuarela")
            return acuarelaAdapter;
        if (key === "acuarela-mamba")
            return acuarelaMambaAdapter;
        if (key === "crt")
            return crtAdapter;
        if (key === "tela")
            return telaAdapter;
        if (key === "tela-mamba")
            return telaMambaAdapter;
        if (key === "nebula")
            return nebulaAdapter;
        if (key === "nebula-mamba")
            return nebulaMambaAdapter;
        if (key === "nevada")
            return nevadaAdapter;
        if (key === "nevada-mamba")
            return nevadaMambaAdapter;
        return materialAdapter;
    }

    // El regreso a Material sólo puede decidirse cuando las once paletas
    // están resueltas: durante la carga una paleta ausente se ve igual que
    // una pendiente y pisaría el estilo guardado al abrir el panel.
    function reconcileActiveStyle() {
        if (ThemeStyle.autoStyle)
            return;
        if (!root.palettesSettled)
            return;
        if (root.availablePalettes.length === 0)
            return;
        if (root.availablePalettes.indexOf(ThemeStyle.style) === -1)
            ThemeStyle.setStyle("material");
    }

    onAvailablePalettesChanged: root.reconcileActiveStyle()
    onPalettesSettledChanged: root.reconcileActiveStyle()

    readonly property var modeRows: [
        {
            key: "auto",
            label: "Automático",
            note: "06–12 Perla · 12–19 Material · 19–06 OLED."
        },
        {
            key: "manual",
            label: "Manual",
            note: "Eliges el estilo de arriba y se queda."
        }
    ]

    readonly property var barPositionRows: [
        {
            key: "top",
            label: "Arriba",
            note: "Nace del borde superior; la curva cóncava queda arriba."
        },
        {
            key: "bottom",
            // En Modo Marea la barra y la barra dock viven arriba.
            disabled: ShellLayout.mareaActive,
            label: "Abajo",
            note: "Espejada: nace del borde inferior, con la sombra hacia arriba."
        },
        {
            key: "left",
            // En Modo Marea la barra y la barra dock viven arriba.
            disabled: ShellLayout.mareaActive,
            label: "Izquierda",
            note: "Vertical: todo el alto del monitor y el mismo grosor que la horizontal."
        },
        {
            key: "right",
            // En Modo Marea la barra y la barra dock viven arriba.
            disabled: ShellLayout.mareaActive,
            label: "Derecha",
            note: "Vertical espejada: nace del borde derecho."
        }
    ]

    readonly property var dockPositionRows: [
        {
            key: "top",
            label: "Arriba",
            note: "Espejado: se oculta hacia arriba y el borde caliente es el superior.",
            // En Modo Marea el borde superior es de la barra.
            disabled: ShellLayout.mareaActive
        },
        {
            key: "bottom",
            label: "Abajo",
            note: "Se oculta y sube al acercar el ratón al borde inferior."
        },
        {
            key: "left",
            label: "Izquierda",
            note: "Columna vertical: se oculta hacia la izquierda."
        },
        {
            key: "right",
            label: "Derecha",
            note: "Columna vertical: se oculta hacia la derecha."
        }
    ]

    readonly property var dockModeRows: [
        {
            key: "dynamic",
            label: "Dinámico",
            note: "Flota y se oculta"
        },
        {
            key: "anchored",
            label: "Anclado",
            note: "Fijado al borde"
        }
    ]

    readonly property var barModeRows: [
        {
            key: "dynamic",
            label: "Dinámica",
            note: "Flota y se adapta",
            // En Modo Marea la barra va siempre anclada arriba.
            disabled: ShellLayout.mareaActive
        },
        {
            key: "anchored",
            label: "Anclada",
            note: "Fijada al borde de pantalla"
        }
    ]

    readonly property bool dockAnchored: dockConfig.dockPinned === true

    readonly property var scaleRows: [
        {
            key: "0.5",
            label: "50 %",
            note: "Todo a la mitad: cabe mucho más en pantallas pequeñas."
        },
        {
            key: "0.75",
            label: "75 %",
            note: "Algo más compacto que el tamaño de diseño."
        },
        {
            key: "0.8",
            label: "80 %",
            note: "Más compacta sin perder demasiada legibilidad."
        },
        {
            key: "0.9",
            label: "90 %",
            note: "Ligeramente más pequeña que el tamaño de diseño."
        },
        {
            key: "1",
            label: "100 %",
            note: "Tamaño de diseño de la shell."
        },
        {
            key: "1.25",
            label: "125 %",
            note: "Algo más grande, para pantallas de mucha resolución."
        },
        {
            key: "1.5",
            label: "150 %",
            note: "Todo a 1.5x: más cómodo en pantallas muy densas."
        }
    ]

    readonly property string scaleValue: {
        const held = scaleFile.text().trim().replace(/^QT_SCALE_FACTOR=/, "");
        for (let i = 0; i < root.scaleRows.length; i++) {
            if (root.scaleRows[i].key === held)
                return held;
        }
        return "1";
    }

    // La escala es una variable de entorno del servicio, no un ajuste de QML:
    // el drop-in de systemd lee este fichero al arrancar. Se escribe atómico
    // para no dejar texto a medias si la shell se reinicia en ese momento.
    // El drop-in se reescribe aquí también porque quien actualice con un
    // simple git pull no habrá pasado por install.sh.
    readonly property string scalePatch: [
        "import os, sys",
        "path = sys.argv[1]",
        "wanted = sys.argv[2]",
        "dropin = sys.argv[3]",
        "os.makedirs(os.path.dirname(path), exist_ok=True)",
        "tmp = path + '.tmp'",
        "with open(tmp, 'w', encoding='utf-8') as handle:",
        "    handle.write('QT_SCALE_FACTOR=' + wanted + '\\n')",
        "os.replace(tmp, path)",
        "os.makedirs(os.path.dirname(dropin), exist_ok=True)",
        "with open(dropin, 'w', encoding='utf-8') as handle:",
        "    handle.write('[Service]\\nEnvironmentFile=-%h/.config/caparazon/scale.env\\n')"
    ].join("\n")

    // Parche mínimo de dock.json: python3 toca sólo "dockPinned" y conserva
    // la lista de apps ancladas que administra el dock. Escritura atómica
    // (a .tmp y renombrando) para que el watcher del dock nunca lea a medias.
    readonly property string dockModePatch: [
        "import json, os, sys",
        "path = sys.argv[1]",
        "wanted = sys.argv[2] == '1'",
        "os.makedirs(os.path.dirname(path), exist_ok=True)",
        "data = {}",
        "try:",
        "    with open(path, encoding='utf-8') as handle:",
        "        loaded = json.load(handle)",
        "    if isinstance(loaded, dict):",
        "        data = loaded",
        "except (OSError, ValueError):",
        "    data = {}",
        "data['dockPinned'] = wanted",
        "tmp = path + '.tmp'",
        "with open(tmp, 'w', encoding='utf-8') as handle:",
        "    json.dump(data, handle)",
        "os.replace(tmp, path)"
    ].join("\n")

    function noteFor(rows, key) {
        for (let i = 0; i < rows.length; i++) {
            if (rows[i].key === key)
                return rows[i].note;
        }
        return "";
    }

    function shortLabel(label) {
        const words = String(label || "").trim().split(/\s+/);
        if (words.length < 2)
            return words[0] || "";
        const initials = words.slice(1).map(function(word) {
            return word.charAt(0).toUpperCase();
        }).join("");
        return words[0] + " " + initials;
    }

    function labelFor(rows, key) {
        for (let i = 0; i < rows.length; i++) {
            if (rows[i].key === key)
                return rows[i].label;
        }
        return "";
    }

    // Motivo por el que el estilo activo no admite el filo de énfasis; se
    // enseña junto al interruptor cuando queda inhabilitado.
    function borderDisabledReason() {
        if (Theme.neonGlass)
            return "No disponible con Neón.";
        if (Theme.acuarela)
            return "No disponible con Acuarela.";
        if (Theme.tela || Theme.nebula || Theme.nevada)
            return "No disponible con Tela, Nebulosa ni Nevada.";
        if (Theme.crt)
            return "No disponible con Terminal CRT.";
        if (Theme.pixel)
            return "No disponible con Pixel 8 Bits.";
        if (Theme.comic)
            return "No disponible con Cómic.";
        return "No disponible con Liquid Glass.";
    }

    function setDockAnchored(anchored) {
        if (root.dockAnchored === anchored)
            return;
        dockModeWriter.command = [
            "python3", "-c", root.dockModePatch,
            ThemeStyle.configDir + "/dock.json",
            anchored ? "1" : "0"
        ];
        dockModeWriter.running = true;
    }

    function setScale(key) {
        if (root.scaleValue === key)
            return;
        scaleWriter.command = [
            "python3", "-c", root.scalePatch,
            ThemeStyle.configDir + "/scale.env",
            key,
            ThemeStyle.configDir + "/../systemd/user/"
                + "caparazon-shell.service.d/scale.conf"
        ];
        scaleWriter.running = true;
    }

    // El interruptor de sonidos vive en sound.json: se parchea con python3
    // igual que dock.json, por si el archivo gana claves más adelante.
    readonly property string soundPrefsPatch: [
        "import json, os, sys",
        "path = sys.argv[1]",
        "wanted = sys.argv[2] == '1'",
        "os.makedirs(os.path.dirname(path), exist_ok=True)",
        "data = {}",
        "try:",
        "    with open(path, encoding='utf-8') as handle:",
        "        loaded = json.load(handle)",
        "    if isinstance(loaded, dict):",
        "        data = loaded",
        "except (OSError, ValueError):",
        "    data = {}",
        "data['enabled'] = wanted",
        "tmp = path + '.tmp'",
        "with open(tmp, 'w', encoding='utf-8') as handle:",
        "    json.dump(data, handle)",
        "os.replace(tmp, path)"
    ].join("\n")

    readonly property bool soundsEnabled: soundPrefsPanel.enabled

    // El tema de sonido lo aplica Plasma en kdeglobals ([Sounds] Theme);
    // la nota del interruptor lo enseña y watchChanges lo mantiene al día.
    readonly property string soundTheme: root.parseSoundTheme(kdeGlobalsFile.text())

    function setSoundsEnabled(enabled) {
        if (root.soundsEnabled === enabled)
            return;
        soundPrefsWriter.command = [
            "python3", "-c", root.soundPrefsPatch,
            ThemeStyle.configDir + "/sound.json",
            enabled ? "1" : "0"
        ];
        soundPrefsWriter.running = true;
    }

    function parseSoundTheme(text) {
        const lines = String(text).split("\n");
        let inSounds = false;
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line === "[Sounds]") {
                inSounds = true;
                continue;
            }
            if (line.startsWith("["))
                inSounds = false;
            if (inSounds && line.startsWith("Theme="))
                return line.slice(6).trim() || "ocean";
        }
        return "ocean";
    }

    function updateStatusText() {
        if (!UpdateStatus.loaded || UpdateStatus.repo === "")
            return "Actualizaciones no disponibles.";
        if (UpdateStatus.state === "checking")
            return "Buscando actualizaciones…";
        if (UpdateStatus.state === "updating")
            return "Actualizando y reiniciando la shell…";
        if (UpdateStatus.dirty) {
            // El actualizador no toca un repo con cambios locales: la
            // sugerencia es reescribirlos (guardarlos o descartarlos)
            // antes de actualizar — hacerlo con ellos puede romper la
            // shell. Los archivos se nombran (basename) para que el
            // usuario identifique qué parche local bloquea.
            const files = UpdateStatus.dirtyFiles.map(function (f) {
                return f.split("/").pop();
            }).join(", ");
            if (files.length === 0)
                return "Tienes cambios locales: reescríbelos antes de actualizar.";
            return "Cambios locales: " + files +
                ". Reescríbelos antes de actualizar: puede romper la shell.";
        }
        if (UpdateStatus.state === "available")
            return UpdateStatus.pendingText;
        if (UpdateStatus.state === "offline")
            return "Sin conexión; se reintentará sola.";
        if (UpdateStatus.state === "error")
            return "No se pudo actualizar; mira update.log.";
        if (UpdateStatus.state === "uptodate")
            return "Estás al día.";
        return "Se revisa sola cada hora.";
    }

    // Versión compacta del aviso de bloqueo para el hero: como máximo
    // tres archivos nombrados y el resto contado, en dos líneas con
    // elipsis. La lista larga se queda en updateStatusText().
    function updateBlockNote() {
        if (UpdateStatus.state === "error")
            return "No se pudo actualizar; mira update.log.";
        const files = UpdateStatus.dirtyFiles.map(function (f) {
            return f.split("/").pop();
        });
        if (files.length === 0)
            return "Reescribe tus cambios locales antes de actualizar: puede romper la shell.";
        const named = files.slice(0, 3).join(", ");
        const extra = files.length > 3
            ? " +" + (files.length - 3) + " más" : "";
        return "Cambios locales: " + named + extra +
            ". Reescríbelos antes de actualizar.";
    }

    function updateShortText() {
        if (!UpdateStatus.loaded || UpdateStatus.repo === "")
            return "Sin actualizaciones";
        if (UpdateStatus.state === "checking")
            return "Buscando…";
        if (UpdateStatus.state === "updating")
            return "Actualizando…";
        if (UpdateStatus.dirty)
            return "Cambios locales";
        if (UpdateStatus.state === "available")
            return UpdateStatus.behind === 1
                ? "1 pendiente" : UpdateStatus.behind + " pendientes";
        if (UpdateStatus.state === "offline")
            return "Sin conexión";
        if (UpdateStatus.state === "error")
            return "Error";
        if (UpdateStatus.state === "uptodate")
            return "Al día";
        return "Al día";
    }

    // Datos y opciones de la pestaña Shell: canal, información del
    // sistema e historial reciente. La versión y las preferencias viven en
    // UpdateStatus para compartirlas con el actualizador.
    readonly property var shellChannelRows: [
        { key: "stable", label: "Estable", note: "Release" },
        { key: "beta", label: "Beta", note: "Beta" },
        { key: "dev", label: "Desarrollo", note: "Desarrollo" }
    ]

    // Datos técnicos del panel del sistema: etiqueta atenuada y valor en
    // énfasis, como en la rejilla de la propuesta.
    readonly property var shellSystemInfoRows: [
        { label: "Entorno:", value: "Mamba Desktop Environment" },
        { label: "Arquitectura:", value: "x86_64 · Linux" },
        { label: "Motor gráfico:", value: "Wayland / OpenGL" }
    ]

    // Historial reciente: versión, descripción corta y antigüedad.
    readonly property var shellHistoryRows: [
        {
            version: "v3.4.2",
            note: "Parche de estilo y animaciones",
            when: "Hoy"
        },
        {
            version: "v3.4.1",
            note: "Compatibilidad con Liquid Glass",
            when: "Hace 5 días"
        },
        {
            version: "v3.4.0",
            note: "Soporte para múltiples monitores",
            when: "Hace 12 días"
        }
    ]

    property real uptimeSeconds: 0

    function shellChannelLabel(key) {
        for (let i = 0; i < root.shellChannelRows.length; i++) {
            if (root.shellChannelRows[i].key === key)
                return root.shellChannelRows[i].label;
        }
        return "Estable";
    }

    function shellChannelNote(key) {
        for (let i = 0; i < root.shellChannelRows.length; i++) {
            if (root.shellChannelRows[i].key === key)
                return root.shellChannelRows[i].note;
        }
        return "Release";
    }

    function uptimeText() {
        const total = Math.max(0, Math.floor(Number(root.uptimeSeconds) || 0));
        const days = Math.floor(total / 86400);
        const hours = Math.floor((total % 86400) / 3600);
        const mins = Math.floor((total % 3600) / 60);
        if (days > 0)
            return days + "d " + hours + "h";
        if (hours > 0)
            return hours + "h " + mins + "m";
        return mins + "m";
    }

    function lastCheckText() {
        const stamp = Number(UpdateStatus.lastCheckedAt);
        if (!isFinite(stamp) || stamp <= 0)
            return "Sin comprobar";
        const date = new Date(stamp);
        const now = new Date();
        const dayStart = function(value) {
            return new Date(value.getFullYear(), value.getMonth(),
                value.getDate()).getTime();
        };
        const diff = Math.round((dayStart(now) - dayStart(date)) / 86400000);
        const dayLabel = diff <= 0 ? "Hoy"
            : (diff === 1 ? "Ayer" : "Hace " + diff + " días");
        let hours = date.getHours();
        const suffix = hours >= 12 ? "PM" : "AM";
        hours = hours % 12;
        if (hours === 0)
            hours = 12;
        const minutes = date.getMinutes();
        const mm = minutes < 10 ? "0" + minutes : String(minutes);
        return dayLabel + " a las " + hours + ":" + mm + " " + suffix;
    }

    function openChangelog() {
        Quickshell.execDetached([
            "xdg-open",
            "https://github.com/ezku100/caparazon-shell/commits/main"
        ]);
    }

    // Pestaña activa del submenú: "colores", "estilo", "barra" o "shell".
    property string tab: "colores"

    // Qué se está configurando en la tarjeta Barra y dock: "bar", "dock" o
    // "barDock". El selector del encabezado alterna entre los tres; elegir
    // "barDock" activa la Barra dock (la barra absorbe el dock y se retira
    // el dock independiente), las otras dos lo desactivan.
    property string configuring: "bar"

    readonly property real dashboardGap: 10
    readonly property real tabHeight: 58
    // El tablero ocupa todo el alto visible que dejan las pestañas; en
    // pantallas muy bajas conserva un mínimo y el Flickable lo desplaza.
    readonly property real dashboardHeight: Math.max(420,
        root.height - root.tabHeight - root.dashboardGap)


    // Resumen vivo de cada pestaña: paleta y modo, forma y filo, barra y
    // dock, escala y sonido. Se actualiza solo al cambiar los ajustes.
    readonly property var tabRows: [
        {
            key: "colores",
            label: "Colores",
            iconKind: "palette",
            summary: root.labelFor(root.styleRows, ThemeStyle.style)
                + " · " + (ThemeStyle.autoStyle ? "Automático" : "Manual")
        },
        {
            key: "estilo",
            label: "Estilo",
            iconKind: "layout",
            summary: root.labelFor(root.shellShapeRows, ShellLayout.shellShape)
                + " · " + root.labelFor(root.scaleRows, root.scaleValue)
        },
        {
            key: "barra",
            label: "Barra y dock",
            iconKind: "bar",
            summary: root.configuring === "dock"
                ? "Dock: " + root.labelFor(root.dockPositionRows,
                    ShellLayout.effectiveDockPosition).toLowerCase()
                : (root.configuring === "barDock"
                    ? "Barra dock · "
                    : "Barra: ")
                    + root.labelFor(root.barPositionRows, ShellLayout.barPosition)
                        .toLowerCase()
        },
        {
            key: "shell",
            label: "Shell",
            iconKind: "scale",
            summary: root.updateShortText()
        }
    ]

    // Selector Auto / Manual que va en el encabezado de la pestaña Colores.
    Component {
        id: modeSegmented

        SegmentedChoice {
            options: root.modeRows
            value: ThemeStyle.autoStyle ? "auto" : "manual"
            onPicked: (key) => ThemeStyle.setAutoStyle(key === "auto")
        }
    }

    // Selector Barra / Dock / Barra dock que va en el encabezado de la
    // pestaña Barra y dock. Elegir cualquiera de las dos primeras desactiva
    // la Barra dock; elegirla la activa.
    Component {
        id: targetSegmented

        Row {
            id: targetPicker
            anchors.fill: parent
            spacing: 4

            readonly property string value: root.configuring
            readonly property var options: [
                { key: "bar", label: "Barra" },
                { key: "dock", label: "Dock" },
                { key: "barDock", label: "Barra dock" }
            ]

            Repeater {
                model: targetPicker.options

                delegate: Rectangle {
                    id: targetButton

                    required property var modelData

                    readonly property bool current:
                        targetButton.modelData.key === targetPicker.value

                    width: (targetPicker.width
                        - (targetPicker.options.length - 1) * targetPicker.spacing)
                        / targetPicker.options.length
                    height: targetPicker.height
                    radius: ShellLayout.retroRadius(12)
                    color: "transparent"

                    GlassCard {
                        anchors.fill: parent
                        radius: targetButton.radius
                        fill: Theme.chipHover
                        active: targetButton.current
                        bevel: 5
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 4

                        ConfigIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 12
                            height: 12
                            kind: targetButton.modelData.key === "bar"
                                ? "bar"
                                : (targetButton.modelData.key === "dock"
                                    ? "dock" : "layout")
                            color: targetButton.current
                                ? Theme.m3OnPrimary : Theme.text
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: targetButton.modelData.label
                            color: targetButton.current
                                ? Theme.m3OnPrimary : Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const key = targetButton.modelData.key;
                            root.configuring = key;
                            ShellLayout.setBarDockActive(key === "barDock");
                        }
                    }
                }
            }
        }
    }

    Column {
        id: body

        width: root.width
        height: root.height
        spacing: root.dashboardGap

        // Pestañas superiores del submenú. Cada una resume su estado actual
        // y el tablero de debajo ocupa todo el espacio restante.
        RowLayout {
            id: tabStrip

            width: root.width
            height: root.tabHeight
            implicitHeight: height
            spacing: 8

            Repeater {
                model: root.tabRows

                delegate: Rectangle {
                    id: tabItem

                    required property var modelData

                    readonly property bool current:
                        root.tab === tabItem.modelData.key

                    Layout.fillWidth: true
                    Layout.preferredWidth: 120
                    Layout.preferredHeight: root.tabHeight
                    radius: ShellLayout.retroRadius(15)
                    color: "transparent"

                    GlassCard {
                        anchors.fill: parent
                        radius: tabItem.radius
                        fill: Theme.chip
                        active: tabItem.current
                        bevel: 4
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: tabItem.radius
                        color: "transparent"
                        border.width: tabItem.current ? 0 : 1
                        border.color: Theme.m3OutlineVariant
                    }

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: 9
                            rightMargin: 6
                        }
                        spacing: 6

                        Rectangle {
                            Layout.preferredWidth: 24
                            Layout.preferredHeight: 24
                            Layout.alignment: Qt.AlignVCenter
                            radius: ShellLayout.retroRadius(8)
                            color: tabItem.current
                                ? Theme.m3OnPrimary
                                : Theme.m3Primary

                            ConfigIcon {
                                anchors.centerIn: parent
                                width: 15
                                height: 15
                                kind: tabItem.modelData.iconKind
                                color: tabItem.current
                                    ? Theme.m3Primary
                                    : Theme.m3OnPrimary
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                text: tabItem.modelData.label
                                color: tabItem.current
                                    ? Theme.m3OnPrimary
                                    : Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: tabItem.modelData.summary
                                color: tabItem.current
                                    ? Theme.m3OnPrimary
                                    : Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.tab = tabItem.modelData.key
                    }
                }
            }
        }

        Item {
            id: dashboard

            width: root.width
            height: root.dashboardHeight
            implicitHeight: height

            // ── Estilo ───────────────────────────────────────────────
            // Dos columnas equilibradas: a la izquierda la silueta de la
            // shell y el tinte de iconos; a la derecha la escala, el filo
            // de énfasis y los sonidos. Sin tarjetas oscuras anidadas ni
            // rellenos de acento a lo grande: las fichas activas usan el
            // mismo borde de acento que la rejilla de Apariencia.
            ConfigCard {
                id: styleCard

                anchors.fill: parent
                visible: root.tab === "estilo"
                title: "Estilo"
                subtitle: root.labelFor(root.shellShapeRows, ShellLayout.shellShape)
                    + " · " + root.labelFor(root.scaleRows, root.scaleValue)
                glyph: "猫"
                contentSpacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // Forma: las cinco siluetas en una sola fila, con la
                    // vista previa grande arriba y el nombre debajo.
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 150
                        spacing: 6

                        Text {
                            text: "Forma"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }

                        RowLayout {
                            readonly property int columns: 5

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 7

                            Repeater {
                                model: root.shellShapeRows

                                delegate: Rectangle {
                                    id: shellStyleChip

                                    required property var modelData

                                    readonly property bool current:
                                        ShellLayout.shellShape === shellStyleChip.modelData.key
                                    readonly property bool detached:
                                        shellStyleChip.modelData.shape === "islas"
                                        || shellStyleChip.modelData.shape === "islas-retro"

                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: ShellLayout.retroRadius(14)
                                    color: "transparent"

                                    GlassCard {
                                        anchors.fill: parent
                                        radius: shellStyleChip.radius
                                        fill: Theme.chip
                                        bevel: 4
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: shellStyleChip.radius
                                        color: "transparent"
                                        border.width: shellStyleChip.current ? 2 : 1
                                        border.color: shellStyleChip.current
                                            ? Theme.m3Primary
                                            : Theme.m3OutlineVariant

                                        Behavior on border.color {
                                            ColorAnimation { duration: Theme.durFast }
                                        }
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 9
                                        spacing: 6

                                        Rectangle {
                                            id: shapePreview

                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: ShellLayout.retroRadius(10)
                                            color: Theme.m3SurfaceContainer

                                            Item {
                                                anchors.centerIn: parent
                                                width: 62
                                                height: 40

                                                // Caparazón, Cápsula y Retro
                                                // llevan su contorno; las
                                                // islas son barras sueltas.
                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    width: 62
                                                    height: 38
                                                    radius: shellStyleChip.modelData.shape === "capsula"
                                                        ? 13
                                                        : (shellStyleChip.modelData.shape === "retro"
                                                            ? 1 : 6)
                                                    color: "transparent"
                                                    border.width: 2
                                                    border.color: Theme.m3OutlineVariant
                                                    visible: !shellStyleChip.detached
                                                }

                                                Rectangle {
                                                    x: (parent.width - width) / 2
                                                    y: shellStyleChip.detached ? 3 : 8
                                                    width: shellStyleChip.detached ? 54 : 44
                                                    height: shellStyleChip.detached ? 13 : 6
                                                    radius: shellStyleChip.detached
                                                        ? (shellStyleChip.modelData.shape === "islas" ? 6 : 1)
                                                        : (shellStyleChip.modelData.shape === "retro" ? 1 : 3)
                                                    color: shellStyleChip.current
                                                        ? Theme.m3Primary : Theme.textDim
                                                }

                                                Rectangle {
                                                    x: (parent.width - width) / 2
                                                    y: shellStyleChip.detached ? 24 : 24
                                                    width: shellStyleChip.detached ? 54 : 44
                                                    height: shellStyleChip.detached ? 13 : 6
                                                    radius: shellStyleChip.detached
                                                        ? (shellStyleChip.modelData.shape === "islas" ? 6 : 1)
                                                        : (shellStyleChip.modelData.shape === "retro" ? 1 : 3)
                                                    color: Theme.textDim
                                                }
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: shellStyleChip.modelData.label
                                            color: Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 9
                                            font.weight: shellStyleChip.current
                                                ? Font.DemiBold : Font.Normal
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ShellLayout.setShellShape(shellStyleChip.modelData.key)
                                    }
                                }
                            }
                        }
                    }

                    // Mitad inferior: tinte de iconos a la izquierda y
                    // escala, filo y sonidos a la derecha.
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 16

                        // Tinte: tres fichas altas que llenan la columna.
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 1
                            spacing: 6

                            Text {
                                text: "Tinte"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 7

                                Repeater {
                                    model: root.tintRows

                                    delegate: Rectangle {
                                        id: tintChip

                                        required property var modelData

                                        readonly property bool on:
                                            tintChip.modelData.key === "bar"
                                                ? ShellLayout.barIconTint
                                                : (tintChip.modelData.key === "dock"
                                                    ? ShellLayout.dockIconTint
                                                    : ShellLayout.appMenuIconTint)

                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Layout.minimumHeight: 90
                                        radius: ShellLayout.retroRadius(14)
                                        color: "transparent"

                                        GlassCard {
                                            anchors.fill: parent
                                            radius: tintChip.radius
                                            fill: Theme.chip
                                            bevel: 4
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: tintChip.radius
                                            color: "transparent"
                                            border.width: tintChip.on ? 2 : 1
                                            border.color: tintChip.on
                                                ? Theme.m3Primary
                                                : Theme.m3OutlineVariant

                                            Behavior on border.color {
                                                ColorAnimation { duration: Theme.durFast }
                                            }
                                        }

                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 6

                                            ConfigIcon {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 18
                                                height: 18
                                                kind: tintChip.modelData.iconKind
                                                color: tintChip.on
                                                    ? Theme.m3Primary : Theme.textDim
                                            }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: tintChip.modelData.label
                                                color: Theme.text
                                                font.family: Theme.fontUI
                                                font.pixelSize: 11
                                                font.weight: Font.DemiBold
                                            }
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (tintChip.modelData.key === "bar")
                                                    ShellLayout.setBarIconTint(!ShellLayout.barIconTint);
                                                else if (tintChip.modelData.key === "dock")
                                                    ShellLayout.setDockIconTint(!ShellLayout.dockIconTint);
                                                else
                                                    ShellLayout.setAppMenuIconTint(!ShellLayout.appMenuIconTint);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Escala, filo de énfasis y sonidos.
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.preferredWidth: 1
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: "Escala"
                                    color: Theme.textDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: "Se aplica al reiniciar la shell."
                                    color: Theme.textDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: 9
                                    elide: Text.ElideRight
                                }
                            }

                            Item {
                                id: scaleGrid

                                readonly property real gap: 7
                                readonly property real cellWidth: (width - gap * 3) / 4
                                readonly property real cellHeight: (height - gap) / 2

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredHeight: 84
                                Layout.minimumHeight: 60

                                Repeater {
                                    model: root.scaleRows

                                    delegate: Rectangle {
                                        id: scaleChip

                                        required property var modelData
                                        required property int index

                                        readonly property bool current:
                                            root.scaleValue === scaleChip.modelData.key
                                        readonly property int row: scaleChip.index < 4 ? 0 : 1
                                        readonly property int col: scaleChip.index < 4
                                            ? scaleChip.index : scaleChip.index - 4
                                        readonly property int rowCount: scaleChip.row === 0 ? 4 : 3
                                        readonly property real rowWidth:
                                            scaleChip.rowCount * scaleGrid.cellWidth
                                            + (scaleChip.rowCount - 1) * scaleGrid.gap

                                        width: scaleGrid.cellWidth
                                        height: scaleGrid.cellHeight
                                        x: (scaleGrid.width - rowWidth) / 2
                                            + col * (width + scaleGrid.gap)
                                        y: row * (height + scaleGrid.gap)
                                        radius: ShellLayout.retroRadius(11)
                                        color: "transparent"

                                        GlassCard {
                                            anchors.fill: parent
                                            radius: scaleChip.radius
                                            fill: Theme.chip
                                            bevel: 4
                                        }

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: scaleChip.radius
                                            color: "transparent"
                                            border.width: scaleChip.current ? 2 : 1
                                            border.color: scaleChip.current
                                                ? Theme.m3Primary
                                                : Theme.m3OutlineVariant

                                            Behavior on border.color {
                                                ColorAnimation { duration: Theme.durFast }
                                            }
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            text: scaleChip.modelData.label
                                            color: Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 11
                                            font.weight: scaleChip.current
                                                ? Font.DemiBold : Font.Normal
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.setScale(scaleChip.modelData.key)
                                        }
                                    }
                                }
                            }

                            // Filo de énfasis: fila con interruptor y acceso a
                            // sus opciones (grosor y color) en una tarjeta
                            // flotante como las de Configs rápidas.
                            Item {
                                id: borderControl

                                property bool optionsOpen: false
                                property string label: "Filo de énfasis"
                                property bool value: ShellLayout.shellAccentBorder
                                property bool available: ShellLayout.shellBorderAllowed

                                Layout.fillWidth: true
                                Layout.preferredHeight: 46
                                opacity: borderControl.available ? 1 : 0.55

                                Rectangle {
                                    anchors.fill: parent
                                    radius: ShellLayout.retroRadius(11)
                                    color: "transparent"

                                    GlassCard {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        fill: Theme.chipHover
                                        bevel: 4
                                    }
                                }

                                Column {
                                    anchors {
                                        left: parent.left
                                        right: borderChevronArea.left
                                        verticalCenter: parent.verticalCenter
                                        leftMargin: 12
                                        rightMargin: 4
                                    }
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: borderControl.label
                                        color: Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        width: parent.width
                                        text: borderControl.available
                                            ? String(ShellLayout.shellBorderWidth) + " px · "
                                                + (ShellLayout.shellBorderCustomColor === ""
                                                    ? "Acento" : "Propio")
                                            : root.borderDisabledReason()
                                        color: Theme.textDim
                                        font.family: Theme.fontUI
                                        font.pixelSize: 9
                                        elide: Text.ElideRight
                                    }
                                }

                                // Zona del chevron: abre la tarjeta flotante
                                // con las opciones del filo.
                                MouseArea {
                                    id: borderChevronArea

                                    anchors {
                                        right: borderSwitch.left
                                        verticalCenter: parent.verticalCenter
                                        rightMargin: 2
                                    }
                                    width: 26
                                    height: parent.height
                                    enabled: borderControl.available
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: borderControl.optionsOpen = !borderControl.optionsOpen

                                    Canvas {
                                        id: borderChevron

                                        anchors.centerIn: parent
                                        width: 12
                                        height: 12
                                        property bool open: borderControl.optionsOpen
                                        property color tint: Theme.textDim

                                        onOpenChanged: requestPaint()
                                        onTintChanged: requestPaint()

                                        onPaint: {
                                            const ctx = getContext("2d");
                                            ctx.clearRect(0, 0, width, height);
                                            ctx.strokeStyle = borderChevron.tint;
                                            ctx.lineWidth = 1.6;
                                            ctx.lineCap = "round";
                                            ctx.lineJoin = "round";
                                            ctx.beginPath();
                                            if (borderChevron.open) {
                                                ctx.moveTo(2, 8);
                                                ctx.lineTo(6, 4);
                                                ctx.lineTo(10, 8);
                                            } else {
                                                ctx.moveTo(2, 4);
                                                ctx.lineTo(6, 8);
                                                ctx.lineTo(10, 4);
                                            }
                                            ctx.stroke();
                                        }
                                    }
                                }

                                // Interruptor del filo.
                                Rectangle {
                                    id: borderSwitch

                                    anchors {
                                        right: parent.right
                                        verticalCenter: parent.verticalCenter
                                        rightMargin: 11
                                    }
                                    width: 38
                                    height: 22
                                    radius: ShellLayout.retroRadius(height / 2)
                                    color: borderControl.value
                                        ? Theme.m3Primary : Theme.chip

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: Theme.durFast
                                            easing.type: Easing.OutCubic
                                        }
                                    }

                                    Rectangle {
                                        width: 14
                                        height: width
                                        radius: ShellLayout.retroRadius(width / 2)
                                        y: (parent.height - height) / 2
                                        x: borderControl.value
                                            ? parent.width - width - 4 : 4
                                        color: borderControl.value
                                            ? Theme.m3OnPrimary : Theme.textDim

                                        Behavior on x {
                                            NumberAnimation {
                                                duration: Theme.durFast
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                        Behavior on color {
                                            ColorAnimation {
                                                duration: Theme.durFast
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: borderControl.available
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: ShellLayout.setShellBorder(!ShellLayout.shellBorder)
                                    }
                                }

                                // Opciones del filo en tarjeta flotante, igual
                                // que los menús de Configs rápidas.
                                FloatingMenu {
                                    id: borderOptionsMenu

                                    open: borderControl.optionsOpen
                                        && borderControl.available
                                    above: true
                                    width: 292

                                    Column {
                                        width: parent.width
                                        spacing: 8

                                        Text {
                                            width: parent.width
                                            text: "Opciones del filo"
                                            color: Theme.textDim
                                            font.family: Theme.fontUI
                                            font.pixelSize: 11
                                        }

                                        Text {
                                            width: parent.width
                                            text: "Grosor"
                                            color: Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                        }

                                        SegmentedChoice {
                                            compact: true
                                            width: parent.width
                                            height: 30
                                            options: root.shellBorderWidthRows
                                            value: String(ShellLayout.shellBorderWidth)
                                            onPicked: (key) => ShellLayout.setShellBorderWidth(parseFloat(key))
                                        }

                                        Text {
                                            width: parent.width
                                            text: "Color"
                                            color: Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                        }

                                        RowLayout {
                                            width: parent.width
                                            spacing: 8

                                            SegmentedChoice {
                                                compact: true
                                                Layout.fillWidth: true
                                                height: 30
                                                options: root.shellBorderRows
                                                value: ShellLayout.shellBorderCustomColor === ""
                                                    ? "accent" : "custom"
                                                onPicked: (key) => {
                                                    if (key === "accent") {
                                                        ShellLayout.setShellBorderCustomColor("");
                                                    } else {
                                                        // Arranca en el color
                                                        // propio guardado o,
                                                        // si no hay, en el
                                                        // acento actual.
                                                        borderControl.optionsOpen = false;
                                                        borderColorPicker.open(
                                                            ShellLayout.shellBorderCustomColor !== ""
                                                                ? ShellLayout.shellBorderCustomColor
                                                                : Theme.m3Primary);
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                Layout.preferredWidth: 38
                                                Layout.preferredHeight: 26
                                                radius: ShellLayout.retroRadius(7)
                                                color: Theme.shellOutlineColor
                                                border.width: 1
                                                border.color: Theme.m3OutlineVariant
                                            }
                                        }

                                        Text {
                                            width: parent.width
                                            text: ShellLayout.shellAccentBorder
                                                ? "Grosor y color del filo en barra, dock, menús y tarjetas."
                                                : "Actívalo para aplicarlo en la shell."
                                            color: Theme.textDim
                                            font.family: Theme.fontUI
                                            font.pixelSize: 10
                                            wrapMode: Text.WordWrap
                                        }
                                    }
                                }
                            }

                            SettingSwitch {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 46
                                label: "Sonidos de eventos"
                                note: "Tema: " + root.soundTheme
                                value: root.soundsEnabled
                                onToggled: root.setSoundsEnabled(!root.soundsEnabled)
                            }
                        }
                    }
                }
            }

            // ── Colores ──────────────────────────────────────────────
            // Apariencia: las 23 paletas con su vista previa real, en una
            // rejilla que estira las filas para llenar todo el tablero.
            ConfigCard {
                id: appearanceCard

                anchors.fill: parent
                visible: root.tab === "colores"
                title: "Apariencia"
                subtitle: root.labelFor(root.styleRows, ThemeStyle.style)
                    + " · " + (ThemeStyle.autoStyle ? "Automático" : "Manual")
                iconKind: "palette"
                headerAction: modeSegmented
                headerActionWidth: 220
                contentSpacing: 8

                // Veintitrés estilos: rejilla de 8 columnas (8+8+7) para
                // que las paletitas llenen el ancho y el alto disponibles.
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 8
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: root.styleRows

                        delegate: Rectangle {
                            id: row

                            required property var modelData

                            readonly property bool current:
                                ThemeStyle.style === row.modelData.key
                            readonly property bool available:
                                root.availablePalettes.indexOf(row.modelData.key) !== -1
                                && (!ShellLayout.mareaActive
                                    || ThemeStyle.isNormalStyle(row.modelData.key))

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: ShellLayout.retroRadius(14)
                            color: Theme.chip
                            border.width: row.current ? 2 : 1
                            border.color: row.current
                                ? Theme.m3Primary
                                : Theme.m3OutlineVariant
                            opacity: row.available ? 1 : 0.5

                            Behavior on color {
                                ColorAnimation { duration: Theme.durFast }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 5

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: ShellLayout.retroRadius(10)
                                    border.width: 1
                                    border.color: Theme.m3OutlineVariant
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop {
                                            position: 0.0
                                            color: root.previewFor(row.modelData.key)
                                                .surfaceContainer
                                        }
                                        GradientStop {
                                            position: 1.0
                                            color: root.previewFor(row.modelData.key)
                                                .surfaceContainerHigh
                                        }
                                    }

                                    Rectangle {
                                        anchors {
                                            top: parent.top
                                            left: parent.left
                                            margins: 6
                                        }
                                        width: parent.width * 0.6
                                        height: 6
                                        radius: ShellLayout.retroRadius(3)
                                        color: root.previewFor(row.modelData.key)
                                            .surfaceContainerHigh
                                    }

                                    Rectangle {
                                        anchors {
                                            bottom: parent.bottom
                                            left: parent.left
                                            margins: 6
                                        }
                                        width: parent.width * 0.34
                                        height: 7
                                        radius: ShellLayout.retroRadius(3.5)
                                        color: root.previewFor(row.modelData.key)
                                            .primary
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: root.shortLabel(row.modelData.label)
                                    color: Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 9
                                    font.weight: row.current
                                        ? Font.DemiBold : Font.Normal
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    wrapMode: Text.NoWrap
                                    maximumLineCount: 1
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: row.available
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ThemeStyle.setAutoStyle(false);
                                    ThemeStyle.setStyle(row.modelData.key);
                                }
                            }
                        }
                    }
                }
            }

            // ── Barra y dock ─────────────────────────────────────────
            ConfigCard {
                id: layoutCard

                // Estado local de la vista previa: iluminar el marco al
                // "previsualizar en pantalla" y ocultar los indicadores
                // decorativos del mock sin tocar la shell real.
                property bool previewSpotlight: false
                property bool previewIndicators: true

                anchors.fill: parent
                visible: root.tab === "barra"
                title: "Barra y dock"
                subtitle: "Configuración de barra, dock y elementos de pantalla"
                iconKind: "layout"
                headerAction: targetSegmented
                headerActionWidth: 240

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 14

                    // ── Vista previa interactiva ─────────────────────────
                    Rectangle {
                        id: desktopPreview

                        Layout.preferredWidth: 238
                        Layout.fillHeight: true
                        radius: ShellLayout.retroRadius(16)
                        color: "transparent"

                        GlassCard {
                            anchors.fill: parent
                            radius: desktopPreview.radius
                            fill: Theme.chip
                            bevel: 4
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: "transparent"
                            border.width: 1
                            border.color: Theme.m3OutlineVariant
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 7

                            Column {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    width: parent.width
                                    text: "Vista previa interactiva"
                                    color: Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }

                                Text {
                                    width: parent.width
                                    text: "Visualización"
                                    color: Theme.textDim
                                    font.family: Theme.fontUI
                                    font.pixelSize: 9
                                }
                            }

                            // Escritorio simulado: fondo, barra, dock y una
                            // ventana tenue para leer la composición.
                            Rectangle {
                                id: previewSurface

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 96
                                radius: ShellLayout.retroRadius(12)
                                color: Theme.m3SurfaceContainer
                                border.width: 1
                                border.color: layoutCard.previewSpotlight
                                    ? Theme.m3Primary : Theme.m3OutlineVariant
                                clip: true

                                Behavior on border.color {
                                    ColorAnimation { duration: Theme.durFast }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        GradientStop {
                                            position: 0.0
                                            color: Qt.rgba(
                                                Theme.m3Primary.r,
                                                Theme.m3Primary.g,
                                                Theme.m3Primary.b, 0.45)
                                        }
                                        GradientStop {
                                            position: 1.0
                                            color: Theme.m3SurfaceContainer
                                        }
                                    }
                                }

                                Rectangle {
                                    x: previewSurface.width * 0.52
                                    y: -height * 0.28
                                    width: previewSurface.height * 0.82
                                    height: width
                                    radius: ShellLayout.retroRadius(width / 2)
                                    color: Theme.m3Primary
                                    opacity: 0.24
                                }

                                Rectangle {
                                    x: previewSurface.width * 0.06
                                    y: previewSurface.height * 0.52
                                    width: previewSurface.height * 0.5
                                    height: width
                                    radius: ShellLayout.retroRadius(width / 2)
                                    color: Theme.m3Primary
                                    opacity: 0.14
                                }

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: parent.width * 0.46
                                    height: parent.height * 0.38
                                    radius: ShellLayout.retroRadius(6)
                                    color: Qt.rgba(
                                        Theme.surface.r,
                                        Theme.surface.g,
                                        Theme.surface.b, 0.62)
                                    border.width: 1
                                    border.color: Theme.m3OutlineVariant

                                    Rectangle {
                                        x: 7
                                        y: 7
                                        width: parent.width - 14
                                        height: 4
                                        radius: ShellLayout.retroRadius(2)
                                        color: Theme.textDim
                                        opacity: 0.45
                                    }

                                    Rectangle {
                                        x: 7
                                        y: 17
                                        width: parent.width * 0.58
                                        height: 4
                                        radius: ShellLayout.retroRadius(2)
                                        color: Theme.m3Primary
                                        opacity: 0.55
                                    }
                                }

                                // Barra: respeta borde, ancho y aire reales.
                                Rectangle {
                                    id: previewBar

                                    readonly property bool horizontal:
                                        ShellLayout.barPosition === "top"
                                        || ShellLayout.barPosition === "bottom"
                                    readonly property real floating:
                                        ShellLayout.shellCapsule
                                        && !ShellLayout.barAttachedToEdge
                                        ? Math.min(7,
                                            ShellLayout.barFloatingGap * 0.35)
                                        : 0
                                    readonly property real edgePad: 7 + floating

                                    width: previewBar.horizontal
                                        ? (ShellLayout.barFullWidth
                                            ? previewSurface.width
                                                - 2 * (6 + Math.min(12,
                                                    ShellLayout.barFullWidthGap * 0.35))
                                            : previewSurface.width * 0.88)
                                        : 14
                                    height: previewBar.horizontal
                                        ? (ShellLayout.barDockActive ? 19 : 15)
                                        : Math.max(56,
                                            previewSurface.height * 0.7)
                                    x: ShellLayout.barPosition === "left"
                                        ? previewBar.edgePad
                                        : (ShellLayout.barPosition === "right"
                                            ? previewSurface.width - width
                                                - previewBar.edgePad
                                            : (previewSurface.width - width) / 2)
                                    y: ShellLayout.barPosition === "top"
                                        ? previewBar.edgePad
                                        : (ShellLayout.barPosition === "bottom"
                                            ? previewSurface.height - height
                                                - previewBar.edgePad
                                            : (previewSurface.height - height) / 2)
                                    radius: ShellLayout.retroRadius(6)
                                    color: Theme.m3Primary
                                    opacity: root.configuring !== "dock" ? 1 : 0.45

                                    Behavior on opacity {
                                        NumberAnimation { duration: Theme.durFast }
                                    }

                                    Row {
                                        anchors.centerIn: parent
                                        visible: layoutCard.previewIndicators
                                            && previewBar.horizontal
                                        spacing: 4

                                        Repeater {
                                            model: ShellLayout.barDockActive ? 5 : 4

                                            delegate: Rectangle {
                                                width: 4
                                                height: 4
                                                radius: ShellLayout.retroRadius(2)
                                                color: Theme.m3OnPrimary
                                                opacity: 0.9
                                            }
                                        }
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        visible: layoutCard.previewIndicators
                                            && !previewBar.horizontal
                                        spacing: 4

                                        Repeater {
                                            model: 4

                                            delegate: Rectangle {
                                                width: 4
                                                height: 4
                                                radius: ShellLayout.retroRadius(2)
                                                color: Theme.m3OnPrimary
                                                opacity: 0.9
                                            }
                                        }
                                    }
                                }

                                // Dock independiente: desaparece con la
                                // Barra dock activa.
                                Rectangle {
                                    id: previewDock

                                    visible: !ShellLayout.barDockActive
                                    readonly property string edge:
                                        ShellLayout.effectiveDockPosition
                                    readonly property bool horizontal:
                                        previewDock.edge === "top"
                                        || previewDock.edge === "bottom"
                                    readonly property real floating:
                                        ShellLayout.shellCapsule
                                        && !ShellLayout.dockAttachedToEdge
                                        ? Math.min(7,
                                            ShellLayout.dockFloatingGap * 0.35)
                                        : 0
                                    readonly property real edgePad: 7 + floating

                                    width: previewDock.horizontal
                                        ? Math.max(58,
                                            Math.round(previewSurface.width * 0.5))
                                        : 16
                                    height: previewDock.horizontal
                                        ? 18
                                        : Math.max(46,
                                            Math.round(previewSurface.height * 0.5))
                                    x: previewDock.edge === "left"
                                        ? previewDock.edgePad
                                        : (previewDock.edge === "right"
                                            ? previewSurface.width - width
                                                - previewDock.edgePad
                                            : (previewSurface.width - width) / 2)
                                    y: previewDock.edge === "top"
                                        ? previewDock.edgePad
                                        : (previewDock.edge === "bottom"
                                            ? previewSurface.height - height
                                                - previewDock.edgePad
                                            : (previewSurface.height - height) / 2)
                                    radius: ShellLayout.retroRadius(7)
                                    color: Theme.m3SurfaceContainerHighest
                                    border.width: 1
                                    border.color: Theme.m3OutlineVariant
                                    opacity: root.configuring === "dock" ? 1 : 0.6

                                    Behavior on opacity {
                                        NumberAnimation { duration: Theme.durFast }
                                    }

                                    Row {
                                        anchors.centerIn: parent
                                        visible: layoutCard.previewIndicators
                                            && previewDock.horizontal
                                        spacing: 4

                                        Repeater {
                                            model: 5

                                            delegate: Rectangle {
                                                required property int index
                                                width: 6
                                                height: 6
                                                radius: ShellLayout.retroRadius(2)
                                                color: index % 2 === 0
                                                    ? Theme.m3Primary : Theme.text
                                            }
                                        }
                                    }

                                    Column {
                                        anchors.centerIn: parent
                                        visible: layoutCard.previewIndicators
                                            && !previewDock.horizontal
                                        spacing: 4

                                        Repeater {
                                            model: 4

                                            delegate: Rectangle {
                                                required property int index
                                                width: 6
                                                height: 6
                                                radius: ShellLayout.retroRadius(2)
                                                color: index % 2 === 0
                                                    ? Theme.m3Primary : Theme.text
                                            }
                                        }
                                    }
                                }
                            }

                            // Acciones de la vista previa, apiladas como
                            // píldoras de cristal.
                            Rectangle {
                                id: previewScreenPill

                                Layout.fillWidth: true
                                Layout.preferredHeight: 26
                                radius: ShellLayout.retroRadius(12)
                                color: "transparent"

                                GlassCard {
                                    anchors.fill: parent
                                    radius: previewScreenPill.radius
                                    fill: Theme.chipHover
                                    active: layoutCard.previewSpotlight
                                    bevel: 4
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 9
                                    anchors.rightMargin: 9
                                    spacing: 6

                                    ConfigIcon {
                                        Layout.preferredWidth: 12
                                        Layout.preferredHeight: 12
                                        kind: "monitor"
                                        color: layoutCard.previewSpotlight
                                            ? Theme.m3OnPrimary : Theme.textDim
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Previsualizar en pantalla"
                                        color: layoutCard.previewSpotlight
                                            ? Theme.m3OnPrimary : Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: layoutCard.previewSpotlight
                                        = !layoutCard.previewSpotlight
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 26
                                radius: ShellLayout.retroRadius(12)
                                color: "transparent"

                                GlassCard {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    fill: Theme.chipHover
                                    bevel: 4
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 9
                                    anchors.rightMargin: 9
                                    spacing: 6

                                    ConfigIcon {
                                        Layout.preferredWidth: 12
                                        Layout.preferredHeight: 12
                                        kind: "palette"
                                        color: Theme.textDim
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Tema: " + root.labelFor(
                                            root.styleRows, ThemeStyle.style)
                                        color: Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            Rectangle {
                                id: previewIndicatorsPill

                                Layout.fillWidth: true
                                Layout.preferredHeight: 26
                                radius: ShellLayout.retroRadius(12)
                                color: "transparent"

                                GlassCard {
                                    anchors.fill: parent
                                    radius: previewIndicatorsPill.radius
                                    fill: Theme.chipHover
                                    bevel: 4
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 9
                                    anchors.rightMargin: 9
                                    spacing: 6

                                    ConfigIcon {
                                        Layout.preferredWidth: 12
                                        Layout.preferredHeight: 12
                                        kind: "bars"
                                        color: layoutCard.previewIndicators
                                            ? Theme.m3Primary : Theme.textDim
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Mostrar indicadores"
                                        color: Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: layoutCard.previewIndicators
                                        = !layoutCard.previewIndicators
                                }
                            }
                        }
                    }

                    // ── Controles de barra y dock ───────────────────────
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 0

                        // Modo: dinámica/flotante o anclada/fijada.
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                text: "Modo"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }

                            Item {
                                id: modePicker

                                readonly property var options: root.configuring !== "dock"
                                    ? root.barModeRows : root.dockModeRows
                                readonly property string value: root.configuring !== "dock"
                                    ? (ShellLayout.effectiveBarAnchored ? "anchored" : "dynamic")
                                    : (root.dockAnchored ? "anchored" : "dynamic")

                                Layout.fillWidth: true
                                Layout.preferredHeight: 46

                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 6

                                    Repeater {
                                        model: modePicker.options

                                        delegate: Rectangle {
                                            id: modeCard

                                            required property var modelData

                                            readonly property bool optionDisabled:
                                                modeCard.modelData.disabled === true
                                            readonly property bool current:
                                                modePicker.value === modeCard.modelData.key

                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: ShellLayout.retroRadius(11)
                                            color: "transparent"
                                            opacity: modeCard.optionDisabled ? 0.35 : 1

                                            GlassCard {
                                                anchors.fill: parent
                                                radius: modeCard.radius
                                                fill: Theme.chipHover
                                                active: modeCard.current
                                                bevel: 4
                                            }

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: modeCard.radius
                                                color: "transparent"
                                                visible: !modeCard.current
                                                border.width: 1
                                                border.color: Theme.m3OutlineVariant
                                            }

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 8
                                                spacing: 7

                                                Rectangle {
                                                    Layout.preferredWidth: 26
                                                    Layout.preferredHeight: 26
                                                    radius: ShellLayout.retroRadius(8)
                                                    color: modeCard.current
                                                        ? Qt.rgba(
                                                            Theme.m3OnPrimary.r,
                                                            Theme.m3OnPrimary.g,
                                                            Theme.m3OnPrimary.b, 0.18)
                                                        : Theme.chip

                                                    ConfigIcon {
                                                        anchors.centerIn: parent
                                                        width: 14
                                                        height: 14
                                                        kind: root.configuring !== "dock"
                                                            ? "bar" : "dock"
                                                        color: modeCard.current
                                                            ? Theme.m3OnPrimary
                                                            : Theme.m3Primary
                                                    }
                                                }

                                                ColumnLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 0

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: modeCard.modelData.label
                                                        color: modeCard.current
                                                            ? Theme.m3OnPrimary
                                                            : Theme.text
                                                        font.family: Theme.fontUI
                                                        font.pixelSize: 11
                                                        font.weight: Font.DemiBold
                                                        elide: Text.ElideRight
                                                    }

                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: modeCard.modelData.note
                                                        color: modeCard.current
                                                            ? Qt.rgba(
                                                                Theme.m3OnPrimary.r,
                                                                Theme.m3OnPrimary.g,
                                                                Theme.m3OnPrimary.b, 0.78)
                                                            : Theme.textDim
                                                        font.family: Theme.fontUI
                                                        font.pixelSize: 9
                                                        elide: Text.ElideRight
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                enabled: !modeCard.optionDisabled
                                                cursorShape: modeCard.optionDisabled
                                                    ? Qt.ArrowCursor
                                                    : Qt.PointingHandCursor
                                                onClicked: {
                                                    const key = modeCard.modelData.key;
                                                    if (root.configuring !== "dock")
                                                        ShellLayout.setBarAnchored(key === "anchored");
                                                    else
                                                        root.setDockAnchored(key === "anchored");
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Item {
                            Layout.fillHeight: true
                            Layout.minimumHeight: 4
                        }

                        // Posición: cuatro fichas con su flecha y nombre.
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                text: "Posición"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }

                            PositionPicker {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                height: 36
                                options: root.configuring !== "dock"
                                    ? root.barPositionRows : root.dockPositionRows
                                value: root.configuring !== "dock"
                                    ? ShellLayout.barPosition
                                    : ShellLayout.effectiveDockPosition
                                onPicked: (key) => {
                                    if (root.configuring !== "dock")
                                        ShellLayout.setBarPosition(key);
                                    else
                                        ShellLayout.setDockPosition(key);
                                }
                            }
                        }

                        Item {
                            Layout.fillHeight: true
                            Layout.minimumHeight: 4
                        }

                        // Ancho y margen: interruptor, presets de ancho y
                        // margen lateral deslizable/saltando por tramos.
                        ColumnLayout {
                            visible: root.configuring !== "dock"
                                && (ShellLayout.barPosition === "top"
                                    || ShellLayout.barPosition === "bottom")
                            Layout.fillWidth: true
                            spacing: 4

                            Text {
                                text: "Ancho y Margen"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                CompactToggle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 32
                                    label: "A todo lo ancho"
                                    value: ShellLayout.barWidth >= 0.999
                                    onToggled: ShellLayout.setBarFullWidth(
                                        !(ShellLayout.barWidth >= 0.999))
                                }

                                SegmentedChoice {
                                    compact: true
                                    Layout.preferredWidth: 236
                                    Layout.preferredHeight: 32
                                    height: 32
                                    options: [
                                        { key: "auto", label: "Automático" },
                                        { key: "compact", label: "Compacto" },
                                        { key: "full", label: "Completo" }
                                    ]
                                    value: ShellLayout.barWidthPreset
                                    onPicked: (key) => ShellLayout.setBarWidthPreset(key)
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                // Deslizador discreto del margen lateral:
                                // salta entre los valores reales 0..30.
                                Item {
                                    id: marginSlider

                                    readonly property var gaps:
                                        ShellLayout.fullWidthGapOptions
                                    readonly property int currentIndex:
                                        Math.max(0, gaps.indexOf(
                                            ShellLayout.barFullWidthGap))

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 24
                                    // Sigue en su sitio aunque no aplique: se
                                    // atenúa y deja de responder al puntero.
                                    opacity: ShellLayout.barFullWidth ? 1 : 0.4

                                    function gapAt(x) {
                                        if (width <= 0)
                                            return 0;
                                        const frac = Math.max(0, Math.min(1,
                                            (x - 12) / Math.max(1, width - 24)));
                                        return gaps[Math.round(frac
                                            * (gaps.length - 1))];
                                    }

                                    Text {
                                        anchors {
                                            left: parent.left
                                            verticalCenter: parent.verticalCenter
                                        }
                                        text: "↔"
                                        color: Theme.textDim
                                        font.family: Theme.fontUI
                                        font.pixelSize: 12
                                    }

                                    Rectangle {
                                        id: marginTrack

                                        anchors {
                                            left: parent.left
                                            right: parent.right
                                            verticalCenter: parent.verticalCenter
                                            leftMargin: 18
                                            rightMargin: 18
                                        }
                                        height: 4
                                        radius: ShellLayout.retroRadius(2)
                                        color: Theme.chipHover

                                        Rectangle {
                                            width: marginTrack.width
                                                * marginSlider.currentIndex
                                                / Math.max(1,
                                                    marginSlider.gaps.length - 1)
                                            height: parent.height
                                            radius: parent.radius
                                            color: Theme.m3Primary
                                        }

                                        Rectangle {
                                            width: 12
                                            height: 12
                                            radius: ShellLayout.retroRadius(6)
                                            y: (parent.height - height) / 2
                                            x: (marginTrack.width - width)
                                                * marginSlider.currentIndex
                                                / Math.max(1,
                                                    marginSlider.gaps.length - 1)
                                            color: Theme.m3Primary
                                            border.width: 1
                                            border.color: Theme.m3OnPrimary
                                        }
                                    }

                                    Text {
                                        anchors {
                                            right: parent.right
                                            verticalCenter: parent.verticalCenter
                                        }
                                        text: "↔"
                                        color: Theme.textDim
                                        font.family: Theme.fontUI
                                        font.pixelSize: 12
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        enabled: ShellLayout.barFullWidth
                                        cursorShape: enabled
                                            ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onPressed: (mouse) =>
                                            ShellLayout.setBarFullWidthGap(
                                                marginSlider.gapAt(mouse.x))
                                        onPositionChanged: (mouse) => {
                                            if (pressed)
                                                ShellLayout.setBarFullWidthGap(
                                                    marginSlider.gapAt(mouse.x));
                                        }
                                    }
                                }

                                SegmentedChoice {
                                    compact: true
                                    available: root.configuring !== "dock"
                                        && ShellLayout.barFullWidth
                                    Layout.preferredWidth: 236
                                    Layout.preferredHeight: 24
                                    height: 24
                                    visible: root.configuring !== "dock"
                                    options: root.fullWidthGapRows
                                    value: String(ShellLayout.barFullWidthGap)
                                    onPicked: (key) => ShellLayout.setBarFullWidthGap(
                                        parseInt(key, 10))
                                }
                            }
                        }

                        Item {
                            Layout.fillHeight: true
                            Layout.minimumHeight: 4
                        }

                        // Borde y separación: pegado al filo o aire elegible.
                        ColumnLayout {
                            id: attachRow

                            readonly property bool attached: root.configuring !== "dock"
                                ? ShellLayout.barAttachedToEdge
                                : ShellLayout.dockAttachedToEdge

                            visible: ShellLayout.shellCapsule
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                text: "Borde y Separación"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                CompactToggle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 32
                                    label: attachRow.attached ? "Pegada al borde" : "Pegada"
                                    value: attachRow.attached
                                    onToggled: {
                                        if (root.configuring !== "dock")
                                            ShellLayout.setBarAttachedToEdge(!ShellLayout.barAttachedToEdge);
                                        else
                                            ShellLayout.setDockAttachedToEdge(!ShellLayout.dockAttachedToEdge);
                                    }
                                }

                                SegmentedChoice {
                                    compact: true
                                    available: !attachRow.attached
                                    Layout.preferredWidth: 188
                                    Layout.preferredHeight: 32
                                    height: 32
                                    options: root.floatingGapRows
                                    value: String(root.configuring !== "dock"
                                        ? ShellLayout.barFloatingGap
                                        : ShellLayout.dockFloatingGap)
                                    onPicked: (key) => {
                                        if (root.configuring !== "dock")
                                            ShellLayout.setBarFloatingGap(parseInt(key, 10));
                                        else
                                            ShellLayout.setDockFloatingGap(parseInt(key, 10));
                                    }
                                }
                            }
                        }

                        // Apps de la Barra dock: una fila compacta extra que
                        // sólo aparece cuando ese modo está activo.
                        RowLayout {
                            visible: root.configuring === "barDock"
                            Layout.fillWidth: true
                            Layout.preferredHeight: 24
                            spacing: 6

                            ConfigIcon {
                                Layout.preferredWidth: 12
                                Layout.preferredHeight: 12
                                kind: "apps"
                                color: Theme.textDim
                            }

                            Text {
                                text: "Apps"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }

                            SegmentedChoice {
                                compact: true
                                Layout.fillWidth: true
                                Layout.preferredHeight: 24
                                height: 24
                                options: [
                                    { key: "0", label: "Auto" },
                                    { key: "8", label: "8" },
                                    { key: "10", label: "10" },
                                    { key: "12", label: "12" },
                                    { key: "15", label: "15" },
                                    { key: "18", label: "18" }
                                ]
                                value: String(ShellLayout.barDockMaxApps)
                                onPicked: (key) => ShellLayout.setBarDockMaxApps(
                                    parseInt(key, 10))
                            }
                        }

                        Item {
                            Layout.fillHeight: true
                            Layout.minimumHeight: 4
                        }

                        // Monitores y visibilidad.
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3

                            Text {
                                text: "Monitores y Visibilidad"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                CompactToggle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 42
                                    label: "Monitor Principal"
                                    description: root.configuring !== "dock"
                                        ? "Barra en el monitor principal"
                                        : "Dock en el monitor principal"
                                    value: root.configuring !== "dock"
                                        ? ShellLayout.barOnPrimary : ShellLayout.dockOnPrimary
                                    available: root.configuring !== "dock"
                                        ? (!ShellLayout.barOnPrimary
                                            || ShellLayout.barPrimaryCanTurnOff)
                                        : true
                                    onToggled: {
                                        if (root.configuring !== "dock")
                                            ShellLayout.setBarOnPrimary(!ShellLayout.barOnPrimary);
                                        else
                                            ShellLayout.setDockOnPrimary(!ShellLayout.dockOnPrimary);
                                    }
                                }

                                CompactToggle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 42
                                    label: "Monitores Secundarios"
                                    description: root.configuring !== "dock"
                                        ? "Barra en monitores secundarios"
                                        : "Dock en monitores secundarios"
                                    value: root.configuring !== "dock"
                                        ? ShellLayout.barOnSecondary : ShellLayout.dockOnSecondary
                                    onToggled: {
                                        if (root.configuring !== "dock")
                                            ShellLayout.setBarOnSecondary(!ShellLayout.barOnSecondary);
                                        else
                                            ShellLayout.setDockOnSecondary(!ShellLayout.dockOnSecondary);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── Shell ────────────────────────────────────────────────
            // Rediseño en dos columnas (40/60): a la izquierda el estado
            // principal —emblema con anillo de progreso y glow, metadatos
            // de la versión y las acciones—; a la derecha la información
            // del sistema, el historial reciente y las opciones de
            // actualización. El anillo cuenta el estado de un vistazo:
            // completo y verde al día, ámbar con algo pendiente, rojo con
            // un problema y girando mientras comprueba.
            ConfigCard {
                id: shellCard

                anchors.fill: parent
                visible: root.tab === "shell"
                // Sin cabecera: el hero de la izquierda (emblema, versión,
                // canal y estado) ya hace ese papel y la ficha gana ~60 px
                // de alto para que los tres paneles quepan completos.
                showHeader: false
                contentSpacing: 10

                readonly property bool hasProblem:
                    UpdateStatus.dirty || UpdateStatus.state === "error"
                readonly property bool canCheck: UpdateStatus.loaded
                    && UpdateStatus.repo !== ""
                    && !UpdateStatus.dirty
                    && UpdateStatus.state !== "updating"
                readonly property bool pendingUpdate:
                    UpdateStatus.pending && !UpdateStatus.dirty
                readonly property bool busy:
                    UpdateStatus.state === "updating"
                    || UpdateStatus.state === "checking"
                // Colores de estado: verde al día, ámbar con algo pendiente
                // o sin conexión y rojo con un problema que resolver. Se
                // adaptan a la superficie clara o oscura para mantener el
                // contraste.
                readonly property color okColor: Theme.lightSurface
                    ? "#3E7D46" : "#8FCF8A"
                readonly property color warnColor: Theme.lightSurface
                    ? "#8A6414" : "#E6B45C"
                // Anillo y chip comparten la misma semántica de color.
                readonly property color statusColor:
                    shellCard.hasProblem ? Theme.m3Error
                        : (UpdateStatus.state === "offline"
                            || shellCard.pendingUpdate
                            ? shellCard.warnColor
                            : (shellCard.busy ? Theme.m3Primary
                                : shellCard.okColor))
                // Fracción del círculo que dibuja el anillo: el círculo
                // completo indica que no falta nada; las tres cuartas
                // partes dejan un hueco para la actualización pendiente y
                // el cuarto que gira es el efecto de progreso.
                readonly property real ringSweep:
                    shellCard.busy ? 0.25
                        : (UpdateStatus.state === "offline"
                            || shellCard.pendingUpdate ? 0.75 : 1.0)
                readonly property string actionButtonLabel:
                    shellCard.pendingUpdate
                        ? "Actualizar ahora"
                        : UpdateStatus.state === "updating"
                            ? "Actualizando…"
                            : UpdateStatus.state === "checking"
                                ? "Buscando…"
                                : "Buscar actualizaciones"
                readonly property string statusChipText:
                    shellCard.hasProblem
                        ? (UpdateStatus.dirty
                            ? "Cambios locales" : "Revisar actualización")
                        : (UpdateStatus.state === "offline"
                            ? "Sin conexión"
                            : (UpdateStatus.state === "updating"
                                ? "Actualizando…"
                                : (shellCard.busy ? "Comprobando…"
                                    : "Sistema actualizado")))

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 14

                    // ── Columna izquierda: estado principal (40%) ─────
                    Rectangle {
                        id: shellHero

                        Layout.fillHeight: true
                        Layout.preferredWidth: Math.max(270,
                            Math.round((shellCard.width - 32) * 0.40))
                        radius: ShellLayout.retroRadius(16)
                        color: "transparent"

                        readonly property real emblemSize:
                            Math.max(140, Math.min(212, height * 0.33))

                        GlassCard {
                            anchors.fill: parent
                            radius: shellHero.radius
                            fill: Theme.chip
                            bevel: 5
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: shellHero.radius
                            color: "transparent"
                            border.width: 1
                            border.color: Theme.m3OutlineVariant
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            // Aire ceñido: con el alto real del submenú la
                            // pila completa (emblema, metadatos y botones)
                            // debe caber con holgura sin que nada se salga
                            // de la ficha.
                            spacing: 6

                            // Hero visual: el isotipo 猫 dentro de un anillo
                            // de progreso con glow. El anillo completo dice
                            // de inmediato que el sistema está al día; el
                            // hueco reserva la actualización pendiente y el
                            // cuarto que gira es la comprobación en curso.
                            Item {
                                id: shellEmblem

                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: shellHero.emblemSize
                                Layout.preferredHeight: shellHero.emblemSize
                                // Piso del emblema: si el submenú es bajo,
                                // el anillo se encoge antes que el texto y
                                // los botones siempre caben.
                                Layout.minimumHeight: 110

                                Canvas {
                                    id: emblemRing
                                    anchors.fill: parent
                                    property color accent: shellCard.statusColor
                                    property color base: Theme.m3OutlineVariant
                                    property real sweep: shellCard.ringSweep
                                    onAccentChanged: requestPaint()
                                    onBaseChanged: requestPaint()
                                    onSweepChanged: requestPaint()
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        const cx = width / 2;
                                        const cy = height / 2;
                                        const ringRadius =
                                            Math.min(width, height) / 2 - 8;
                                        ctx.lineCap = "round";
                                        // Pista base del anillo.
                                        ctx.strokeStyle = base;
                                        ctx.lineWidth = 6;
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, ringRadius,
                                            0, Math.PI * 2);
                                        ctx.stroke();
                                        // Arco de progreso con su glow.
                                        ctx.shadowColor = Qt.rgba(
                                            accent.r, accent.g, accent.b, 0.85);
                                        ctx.shadowBlur = 16;
                                        ctx.strokeStyle = accent;
                                        ctx.lineWidth = 6;
                                        ctx.beginPath();
                                        const start = -Math.PI / 2;
                                        ctx.arc(cx, cy, ringRadius, start,
                                            start + Math.PI * 2 * sweep);
                                        ctx.stroke();
                                        // Anillo decorativo interior, sin
                                        // sombra para no doblar el brillo.
                                        ctx.shadowBlur = 0;
                                        ctx.shadowColor = "transparent";
                                        ctx.strokeStyle = Qt.rgba(
                                            accent.r, accent.g, accent.b, 0.30);
                                        ctx.lineWidth = 2;
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, ringRadius - 14,
                                            0, Math.PI * 2);
                                        ctx.stroke();
                                    }

                                    // Mientras comprueba, el cuarto de arco
                                    // gira: el anillo es un indicador de
                                    // progreso indeterminado. Al terminar
                                    // vuelve a cero para que el hueco del
                                    // arco pendiente quede siempre en el
                                    // mismo sitio.
                                    RotationAnimator on rotation {
                                        from: 0
                                        to: 360
                                        duration: 1100
                                        loops: Animation.Infinite
                                        running: shellCard.busy
                                        onRunningChanged:
                                            if (!running) emblemRing.rotation = 0
                                    }
                                }

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: parent.width * 0.69
                                    height: width
                                    radius: ShellLayout.retroRadius(width / 2)
                                    color: Theme.m3SurfaceContainer
                                    border.width: 2
                                    border.color: Qt.rgba(
                                        shellCard.statusColor.r,
                                        shellCard.statusColor.g,
                                        shellCard.statusColor.b, 0.75)

                                    Behavior on border.color {
                                        ColorAnimation {
                                            duration: Theme.durFast
                                            easing.type: Easing.OutCubic
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "猫"
                                        color: shellCard.statusColor
                                        font.family: Theme.fontJP
                                        font.pixelSize: Math.round(
                                            parent.width * 0.60)
                                        font.weight: Font.DemiBold

                                        Behavior on color {
                                            ColorAnimation {
                                                duration: Theme.durFast
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                    }
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 10
                            }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: "Caparazón Shell v"
                                    + UpdateStatus.shellVersion
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 19
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            // Canal y marca de tiempo ceden su sitio al aviso
                            // de bloqueo cuando hay un problema que resolver;
                            // el canal también vive en las opciones de la
                            // derecha.
                            Text {
                                Layout.fillWidth: true
                                visible: !shellCard.hasProblem
                                horizontalAlignment: Text.AlignHCenter
                                text: "Canal: "
                                    + root.shellChannelLabel(UpdateStatus.channel)
                                    + " (" + root.shellChannelNote(
                                        UpdateStatus.channel) + ")"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            // Chip de estado: verde "Sistema actualizado",
                            // ámbar con pendiente o sin conexión y rojo con
                            // un problema que resolver.
                            Rectangle {
                                id: statusChip

                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: statusChipRow.implicitWidth + 20
                                implicitHeight: 24
                                radius: ShellLayout.retroRadius(12)
                                color: Qt.rgba(shellCard.statusColor.r,
                                    shellCard.statusColor.g,
                                    shellCard.statusColor.b, 0.16)
                                border.width: 1
                                border.color: Qt.rgba(
                                    shellCard.statusColor.r,
                                    shellCard.statusColor.g,
                                    shellCard.statusColor.b, 0.45)

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Theme.durFast
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                Behavior on border.color {
                                    ColorAnimation {
                                        duration: Theme.durFast
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                Row {
                                    id: statusChipRow
                                    anchors.centerIn: parent
                                    spacing: 5

                                    ConfigIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 12
                                        height: 12
                                        kind: shellCard.hasProblem
                                            ? "off"
                                            : (shellCard.busy
                                                ? "sync" : "check")
                                        color: shellCard.statusColor
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: shellCard.statusChipText
                                        color: shellCard.statusColor
                                        font.family: Theme.fontUI
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: !shellCard.hasProblem
                                horizontalAlignment: Text.AlignHCenter
                                text: "Última comprobación: "
                                    + root.lastCheckText()
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            // Cuando algo bloquea la actualización se enseña
                            // un aviso compacto (dos líneas como máximo) con
                            // los archivos que estorban; la lista larga vive
                            // en updateStatusText().
                            Text {
                                Layout.fillWidth: true
                                visible: shellCard.hasProblem
                                horizontalAlignment: Text.AlignHCenter
                                text: root.updateBlockNote()
                                color: shellCard.statusColor
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            Item {
                                Layout.fillHeight: true
                                Layout.preferredHeight: 12
                                Layout.minimumHeight: 8
                            }

                            // Botón principal: buscar o aplicar la
                            // actualización pendiente.
                            Rectangle {
                                id: updateButton

                                Layout.fillWidth: true
                                Layout.preferredHeight: 44
                                Layout.minimumHeight: 44
                                radius: ShellLayout.retroRadius(13)
                                color: "transparent"
                                opacity: shellCard.canCheck ? 1 : 0.7

                                GlassCard {
                                    anchors.fill: parent
                                    radius: updateButton.radius
                                    // Destacado con el acento: el relleno
                                    // se refuerza al pasar el ratón y se
                                    // pinta completo cuando hay una
                                    // actualización que aplicar.
                                    fill: shellCard.pendingUpdate
                                        ? Theme.m3Primary
                                        : Qt.rgba(Theme.m3Primary.r,
                                            Theme.m3Primary.g,
                                            Theme.m3Primary.b,
                                            updateMouse.containsMouse
                                                ? 0.26 : 0.14)
                                    active: shellCard.pendingUpdate
                                    bevel: 5
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: updateButton.radius
                                    color: "transparent"
                                    border.width: shellCard.pendingUpdate ? 0 : 1
                                    border.color: Qt.rgba(Theme.m3Primary.r,
                                        Theme.m3Primary.g,
                                        Theme.m3Primary.b,
                                        updateMouse.containsMouse ? 0.95 : 0.75)
                                }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 8

                                    ConfigIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 15
                                        height: 15
                                        kind: "sync"
                                        color: shellCard.pendingUpdate
                                            ? Theme.m3OnPrimary : Theme.text

                                        RotationAnimator on rotation {
                                            from: 0
                                            to: 360
                                            duration: 900
                                            loops: Animation.Infinite
                                            running: shellCard.busy
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: shellCard.actionButtonLabel
                                        color: shellCard.pendingUpdate
                                            ? Theme.m3OnPrimary : Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 14
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: updateMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: shellCard.canCheck
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (UpdateStatus.pending
                                                && !UpdateStatus.dirty)
                                            UpdateStatus.startUpdate();
                                        else
                                            UpdateStatus.refresh();
                                    }
                                }
                            }

                            // Registro de cambios: abre el historial de
                            // commits de la shell en el navegador.
                            Rectangle {
                                id: changelogButton

                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                Layout.minimumHeight: 36
                                radius: ShellLayout.retroRadius(12)
                                color: "transparent"

                                GlassCard {
                                    anchors.fill: parent
                                    radius: changelogButton.radius
                                    fill: Theme.chip
                                    hovered: changelogMouse.containsMouse
                                    bevel: 5
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: changelogButton.radius
                                    color: "transparent"
                                    border.width: 1
                                    border.color: Theme.m3OutlineVariant
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "Registro de cambios"
                                    color: Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    id: changelogMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.openChangelog()
                                }
                            }
                        }
                    }

                    // ── Columna derecha: información y controles (60%) ──
                    // Los paneles miden lo que su contenido necesita; si el
                    // submenú es más bajo que la pila, la columna se
                    // desplaza en vez de desbordar las tarjetas.
                    Flickable {
                        id: shellRightScroll

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        contentWidth: width
                        contentHeight: shellRightColumn.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: contentHeight > height
                        flickableDirection: Flickable.VerticalFlick

                        ColumnLayout {
                            id: shellRightColumn
                            width: shellRightScroll.width
                            spacing: 6

                            // Información del sistema
                            Rectangle {
                                id: systemInfoCard

                                Layout.fillWidth: true
                                // Alto según el contenido: la tarjeta nunca
                                // recorta sus datos, sea cual sea el alto del
                                // submenú.
                                Layout.preferredHeight:
                                    systemInfoContent.implicitHeight + 20
                                Layout.minimumHeight: Layout.preferredHeight
                                radius: ShellLayout.retroRadius(15)
                                color: "transparent"

                                GlassCard {
                                    anchors.fill: parent
                                    radius: systemInfoCard.radius
                                    fill: Theme.chip
                                    bevel: 5
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: systemInfoCard.radius
                                    color: "transparent"
                                    border.width: 1
                                    border.color: Theme.m3OutlineVariant
                                }

                                ColumnLayout {
                                    id: systemInfoContent
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 4

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Información del sistema"
                                        color: Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 14
                                        font.weight: Font.DemiBold
                                    }

                                    // Datos técnicos: etiqueta atenuada y valor
                                    // en énfasis, como la rejilla de la propuesta.
                                    Repeater {
                                        model: root.shellSystemInfoRows

                                        delegate: RowLayout {
                                            id: systemInfoRow
                                            required property var modelData

                                            Layout.fillWidth: true
                                            spacing: 6

                                            Text {
                                                text: systemInfoRow.modelData.label
                                                color: Theme.textDim
                                                font.family: Theme.fontUI
                                                font.pixelSize: 12
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: systemInfoRow.modelData.value
                                                color: Theme.text
                                                font.family: Theme.fontUI
                                                font.pixelSize: 12
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            implicitWidth: performanceRow.implicitWidth + 18
                                            implicitHeight: 22
                                            radius: ShellLayout.retroRadius(8)
                                            color: Theme.chipHover
                                            border.width: 1
                                            border.color: Theme.m3OutlineVariant

                                            Row {
                                                id: performanceRow
                                                anchors.centerIn: parent
                                                spacing: 5

                                                ConfigIcon {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 13
                                                    height: 13
                                                    kind: "trend"
                                                    color: Theme.textDim
                                                }

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: "Rendimiento: Óptimo"
                                                    color: Theme.textDim
                                                    font.family: Theme.fontUI
                                                    font.pixelSize: 11
                                                }
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: uptimeRow.implicitWidth + 18
                                            implicitHeight: 22
                                            radius: ShellLayout.retroRadius(8)
                                            color: Theme.chipHover
                                            border.width: 1
                                            border.color: Theme.m3OutlineVariant

                                            Row {
                                                id: uptimeRow
                                                anchors.centerIn: parent
                                                spacing: 5

                                                ConfigIcon {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    width: 13
                                                    height: 13
                                                    kind: "clock"
                                                    color: Theme.textDim
                                                }

                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    text: "Uptime: " + root.uptimeText()
                                                    color: Theme.textDim
                                                    font.family: Theme.fontUI
                                                    font.pixelSize: 11
                                                }
                                            }
                                        }

                                        Item { Layout.fillWidth: true }
                                    }
                                }
                            }

                            // Historial reciente
                            Rectangle {
                                id: historyCard

                                Layout.fillWidth: true
                                Layout.preferredHeight:
                                    historyContent.implicitHeight + 20
                                Layout.minimumHeight: Layout.preferredHeight
                                radius: ShellLayout.retroRadius(15)
                                color: "transparent"

                                GlassCard {
                                    anchors.fill: parent
                                    radius: historyCard.radius
                                    fill: Theme.chip
                                    bevel: 5
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: historyCard.radius
                                    color: "transparent"
                                    border.width: 1
                                    border.color: Theme.m3OutlineVariant
                                }

                                ColumnLayout {
                                    id: historyContent
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 4

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Historial reciente"
                                        color: Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 14
                                        font.weight: Font.DemiBold
                                    }

                                    Repeater {
                                        model: root.shellHistoryRows

                                        delegate: RowLayout {
                                            id: historyRow
                                            required property var modelData
                                            required property int index

                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 23
                                            spacing: 8

                                            Item {
                                                Layout.preferredWidth: 18
                                                Layout.preferredHeight: 23

                                                Rectangle {
                                                    visible: historyRow.index
                                                        < root.shellHistoryRows.length - 1
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    y: 22
                                                    width: 2
                                                    height: 10
                                                    color: Qt.rgba(Theme.m3Primary.r,
                                                        Theme.m3Primary.g,
                                                        Theme.m3Primary.b, 0.45)
                                                }

                                                Rectangle {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    y: 4
                                                    width: 18
                                                    height: 18
                                                    radius: ShellLayout.retroRadius(9)
                                                    color: Theme.m3Primary

                                                    ConfigIcon {
                                                        anchors.centerIn: parent
                                                        width: 13
                                                        height: 13
                                                        kind: "tick"
                                                        color: Theme.m3OnPrimary
                                                    }
                                                }
                                            }

                                            // Versión en el acento, descripción
                                            // corta y antigüedad atenuada.
                                            Text {
                                                text: historyRow.modelData.version
                                                color: Theme.m3Primary
                                                font.family: Theme.fontUI
                                                font.pixelSize: 12
                                                font.weight: Font.DemiBold
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: "· "
                                                    + historyRow.modelData.note
                                                color: Theme.text
                                                font.family: Theme.fontUI
                                                font.pixelSize: 12
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                text: historyRow.modelData.when
                                                color: Theme.textDim
                                                font.family: Theme.fontUI
                                                font.pixelSize: 11
                                            }
                                        }
                                    }
                                }
                            }

                            // Opciones de actualización
                            Rectangle {
                                id: updateOptionsCard

                                Layout.fillWidth: true
                                Layout.preferredHeight:
                                    optionsContent.implicitHeight + 20
                                Layout.minimumHeight: Layout.preferredHeight
                                radius: ShellLayout.retroRadius(15)
                                color: "transparent"

                                GlassCard {
                                    anchors.fill: parent
                                    radius: updateOptionsCard.radius
                                    fill: Theme.chip
                                    bevel: 5
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: updateOptionsCard.radius
                                    color: "transparent"
                                    border.width: 1
                                    border.color: Theme.m3OutlineVariant
                                }

                                ColumnLayout {
                                    id: optionsContent
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 5

                                    Text {
                                        Layout.fillWidth: true
                                        text: "Opciones de actualización"
                                        color: Theme.text
                                        font.family: Theme.fontUI
                                        font.pixelSize: 14
                                        font.weight: Font.DemiBold
                                    }

                                    // Primero los interruptores interactivos y
                                    // después el selector segmentado del canal.
                                    CompactToggle {
                                        Layout.fillWidth: true
                                        plain: true
                                        label: "Buscar actualizaciones automáticamente"
                                        value: UpdateStatus.autoCheck
                                        onToggled: UpdateStatus.setAutoCheck(
                                            !UpdateStatus.autoCheck)
                                    }

                                    CompactToggle {
                                        Layout.fillWidth: true
                                        plain: true
                                        label: "Descarga en segundo plano"
                                        value: UpdateStatus.backgroundDownload
                                        onToggled: UpdateStatus.setBackgroundDownload(
                                            !UpdateStatus.backgroundDownload)
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 26
                                        spacing: 8

                                        Text {
                                            Layout.fillWidth: true
                                            text: "Canal de actualizaciones"
                                            color: Theme.text
                                            font.family: Theme.fontUI
                                            font.pixelSize: 13
                                            font.weight: Font.Normal
                                            elide: Text.ElideRight
                                        }

                                        SegmentedChoice {
                                            compact: true
                                            subtleSelection: true
                                            Layout.preferredWidth: 204
                                            Layout.preferredHeight: 26
                                            options: root.shellChannelRows
                                            value: UpdateStatus.channel
                                            onPicked: (key) => UpdateStatus.setChannel(key)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    FileView {
        id: dockConfigFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.configDir + "/dock.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: dockConfig
            property bool dockPinned: false
        }
    }

    Process {
        id: dockModeWriter
        onExited: dockConfigFile.reload()
    }

    FileView {
        id: scaleFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.configDir + "/scale.env"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    Process {
        id: scaleWriter
        onExited: shellRestart.running = true
    }

    FileView {
        id: soundPrefsFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.configDir + "/sound.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: soundPrefsPanel
            property bool enabled: true
        }
    }

    Process {
        id: soundPrefsWriter
        onExited: soundPrefsFile.reload()
    }

    FileView {
        id: kdeGlobalsFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: Quickshell.env("HOME") + "/.config/kdeglobals"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    // El reinicio va desacoplado en su propia sesión: si muriera con la shell
    // no llegaría a relanzarla.
    Process {
        id: shellRestart
        command: [
            "setsid", "sh", "-c",
            "sleep 0.5; systemctl --user daemon-reload; systemctl --user restart caparazon-shell.service"
        ]
    }

    // Uptime del sistema para la tarjeta Shell: /proc/uptime se relee una
    // vez por minuto, suficiente para el chip informativo.
    Process {
        id: uptimeProbe
        command: ["cat", "/proc/uptime"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parsed = parseFloat(text.trim().split(/\s+/)[0]);
                if (!isNaN(parsed))
                    root.uptimeSeconds = parsed;
            }
        }
    }

    Timer {
        interval: 60000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: if (!uptimeProbe.running) uptimeProbe.running = true
    }

    FileView {
        id: materialFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("material")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.materialFailed = true

        JsonAdapter {
            id: materialAdapter
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
        }
    }

    FileView {
        id: oledFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("oled")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.oledFailed = true

        JsonAdapter {
            id: oledAdapter
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
        }
    }

    FileView {
        id: perlaFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("perla")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.perlaFailed = true

        JsonAdapter {
            id: perlaAdapter
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
        }
    }

    FileView {
        id: ghostFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("ghost")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.ghostFailed = true

        JsonAdapter {
            id: ghostAdapter
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
        }
    }

    FileView {
        id: mambaNegraFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("mamba-negra")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.mambaNegraFailed = true

        JsonAdapter {
            id: mambaNegraAdapter
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
        }
    }

    FileView {
        id: liquidGlassFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("liquid-glass")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.liquidGlassFailed = true

        JsonAdapter {
            id: liquidGlassAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: comicFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("comic")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.comicFailed = true

        JsonAdapter {
            id: comicAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: vidrioMambaFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("vidrio-mamba")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.vidrioMambaFailed = true

        JsonAdapter {
            id: vidrioMambaAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: tintaMambaFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("tinta-mamba")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.tintaMambaFailed = true

        JsonAdapter {
            id: tintaMambaAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: cristalAnimeFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("cristal-anime")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.cristalAnimeFailed = true

        JsonAdapter {
            id: cristalAnimeAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: mambaAnimeFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("mamba-anime")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.mambaAnimeFailed = true

        JsonAdapter {
            id: mambaAnimeAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: neonFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("neon")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.neonFailed = true

        JsonAdapter {
            id: neonAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: pixelFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("pixel")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.pixelFailed = true

        JsonAdapter {
            id: pixelAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: pixelMambaFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("pixel-mamba")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.pixelMambaFailed = true

        JsonAdapter {
            id: pixelMambaAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: acuarelaFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("acuarela")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.acuarelaFailed = true

        JsonAdapter {
            id: acuarelaAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: acuarelaMambaFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("acuarela-mamba")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.acuarelaMambaFailed = true

        JsonAdapter {
            id: acuarelaMambaAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: crtFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("crt")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.crtFailed = true

        JsonAdapter {
            id: crtAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: telaFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("tela")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.telaFailed = true

        JsonAdapter {
            id: telaAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: nebulaFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("nebula")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.nebulaFailed = true

        JsonAdapter {
            id: nebulaAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: nevadaFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("nevada")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.nevadaFailed = true

        JsonAdapter {
            id: nevadaAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: telaMambaFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("tela-mamba")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.telaMambaFailed = true

        JsonAdapter {
            id: telaMambaAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: nebulaMambaFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("nebula-mamba")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.nebulaMambaFailed = true

        JsonAdapter {
            id: nebulaMambaAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    FileView {
        id: nevadaMambaFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: ThemeStyle.palettePathFor("nevada-mamba")
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoadFailed: root.nevadaMambaFailed = true

        JsonAdapter {
            id: nevadaMambaAdapter
            property string surface: "#141218"
            property string surfaceContainer: "#211f26"
            property string surfaceContainerHigh: "#2b2930"
            property string primary: "#d0bcff"
            property string secondary: "#ccc2dc"
            property string tertiary: "#efb8c8"
        }
    }

    // Selector libre del color del filo: se pinta dentro del panel (sobre
    // el Flickable, fijo en la ventana) con los tokens del tema. Así no
    // abre una ventana nativa detrás de la shell ni pierde su estilo.
    Item {
        id: pickerHost

        x: root.contentX
        y: root.contentY
        width: root.width
        height: root.height
        z: 1000

        ShellColorPicker {
            id: borderColorPicker

            anchors.fill: parent
            title: "Color del filo"
            onAccepted: (hex) => ShellLayout.setShellBorderCustomColor(hex)
        }
    }
}

import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"

/*
  Configs de Caparazón Shell — tablero de apariencia, disposición y escala.

  La propuesta exterior era una ventana independiente con su propia barra
  lateral. En Caparazón ya existe un rail global para las categorías del
  menú secundario, así que aquí se adapta la parte útil: un tablero de
  tarjetas, una vista previa de la barra y el dock, controles compactos y
  previews reales de las paletas.

  Se conservan todas las funciones del panel anterior:

  - las seis paletas se generan con accent-theme y el acento de KDE;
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

  - la escala sigue usando los mismos pasos discretos. El deslizador nuevo
    cae siempre en uno de ellos y, al elegir, reinicia la shell.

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
            key: "capsula",
            label: "Cápsula",
            shape: "capsula"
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
            return { key: String(gap), label: String(gap) };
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
            label: "Abajo",
            note: "Espejada: nace del borde inferior, con la sombra hacia arriba."
        },
        {
            key: "left",
            label: "Izquierda",
            note: "Vertical: todo el alto del monitor y el mismo grosor que la horizontal."
        },
        {
            key: "right",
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
            note: "Se oculta y sube al acercar el ratón al borde."
        },
        {
            key: "anchored",
            label: "Anclado",
            note: "Siempre visible y reserva su franja en pantalla."
        }
    ]

    readonly property var barModeRows: [
        {
            key: "dynamic",
            label: "Dinámica",
            note: "Se oculta y sale al acercar el ratón al borde.",
            // En Modo Marea la barra va siempre anclada arriba.
            disabled: ShellLayout.mareaActive
        },
        {
            key: "anchored",
            label: "Anclada",
            note: "Siempre visible y reserva su franja en pantalla."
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

    readonly property real columnGap: 12
    readonly property real dashboardGap: 8
    readonly property real rightColumnWidth: Math.max(210,
        Math.min(270, (root.width - root.columnGap) * 0.38))
    readonly property real leftColumnWidth: Math.max(260,
        root.width - root.columnGap - root.rightColumnWidth)
    readonly property real rightColumnX: root.leftColumnWidth + root.columnGap

    // Las alturas se derivan del espacio visible del submenú. Así el tablero
    // completo entra en la tarjeta y no necesita un scroll vertical propio.
    readonly property real appearanceHeight: Math.max(240, root.height * 0.52)
    readonly property real layoutHeight: Math.max(230,
        root.height - root.appearanceHeight - root.dashboardGap)
    // La columna derecha reparte su alto entre Estilo (arriba) y Shell
    // (abajo). Estilo reserva sitio para el filo activo; Shell acoge la
    // escala, la actualización y los sonidos. Si la pantalla es muy baja, el
    // Flickable del panel permite desplazarse.
    readonly property real styleHeight: Math.max(250, root.height * 0.48)
    readonly property real shellHeight: Math.max(232,
        root.height - root.styleHeight - root.dashboardGap)

    // Qué se está configurando en la tarjeta Barra y dock: "bar", "dock" o
    // "barDock". El selector del encabezado alterna entre los tres; elegir
    // "barDock" activa la Barra dock (la barra absorbe el dock y se retira
    // el dock independiente), las otras dos lo desactivan.
    property string configuring: "bar"

    // Selector Auto / Manual que va en el encabezado de la tarjeta Apariencia.
    Component {
        id: modeSegmented

        SegmentedChoice {
            options: root.modeRows
            value: ThemeStyle.autoStyle ? "auto" : "manual"
            onPicked: (key) => ThemeStyle.setAutoStyle(key === "auto")
        }
    }

    // Selector Barra / Dock / Barra dock que va en el encabezado de la
    // tarjeta homónima. Elegir cualquiera de las dos primeras desactiva la
    // Barra dock; elegirla la activa.
    Component {
        id: targetSegmented

        SegmentedChoice {
            options: [
                { key: "bar", label: "Barra" },
                { key: "dock", label: "Dock" },
                { key: "barDock", label: "Barra dock" }
            ]
            value: root.configuring
            onPicked: (key) => {
                root.configuring = key;
                ShellLayout.setBarDockActive(key === "barDock");
            }
        }
    }

    Column {
        id: body

        width: root.width
        height: root.height
        spacing: 0

        Item {
            id: dashboard

            width: root.width
            height: Math.max(root.height, shellCard.y + shellCard.height,
                layoutCard.y + layoutCard.height)
            implicitHeight: height

            // Estilo de la shell: forma, filo de énfasis y tinte de iconos.
            // Antes vivían en la tarjeta Shell; ahora la escala ocupa ese
            // hueco y esta tarjeta se dedica a la estética.
            ConfigCard {
                id: styleCard

                x: root.rightColumnX
                y: 0
                width: root.rightColumnWidth
                height: Math.max(root.styleHeight, implicitHeight)
                title: "Estilo"
                subtitle: root.labelFor(root.shellShapeRows, ShellLayout.shellShape)
                    + " · " + (ShellLayout.shellAccentBorder
                        ? "filo " + ShellLayout.shellBorderWidth + " px"
                        : "liso")
                glyph: "猫"
                contentSpacing: 5

                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    columnSpacing: 5
                    rowSpacing: 5

                    Repeater {
                        model: root.shellShapeRows

                        delegate: Rectangle {
                            id: shellStyleChip

                            required property var modelData

                            readonly property bool current:
                                ShellLayout.shellShape === shellStyleChip.modelData.key

                            Layout.fillWidth: true
                            Layout.preferredHeight: 46
                            radius: ShellLayout.retroRadius(11)
                            color: shellStyleChip.current
                                ? Theme.m3Primary
                                : Theme.chipHover

                            Behavior on color {
                                ColorAnimation { duration: Theme.durFast }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 3

                                // Mini shell: distingue la silueta Caparazón
                                // (labio), Cápsula (redondeada) y Retro
                                // (cuadrada). El filo ya no marca la forma.
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 22
                                    height: 15
                                    radius: shellStyleChip.modelData.shape === "capsula"
                                        ? 6
                                        : (shellStyleChip.modelData.shape === "retro" ? 1 : 3)
                                    color: Theme.surface

                                    Rectangle {
                                        x: 4
                                        y: 3
                                        width: parent.width - 8
                                        height: 2
                                        radius: ShellLayout.retroRadius(1)
                                        color: shellStyleChip.current
                                            ? Theme.m3OnPrimary : Theme.m3Primary
                                    }

                                    Rectangle {
                                        x: 4
                                        y: parent.height - 5
                                        width: parent.width - 8
                                        height: 2
                                        radius: ShellLayout.retroRadius(1)
                                        color: shellStyleChip.current
                                            ? Theme.m3OnPrimary : Theme.textDim
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: shellStyleChip.modelData.label
                                    color: shellStyleChip.current
                                        ? Theme.m3OnPrimary : Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 9
                                    font.weight: shellStyleChip.current
                                        ? Font.DemiBold : Font.Normal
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

                // Filo de énfasis: interruptor aparte de la forma (apagado
                // por defecto = liso). Con el filo activo, grosor y color
                // ocupan filas completas para que los siete pasos y el
                // selector de color respiren. En Liquid Glass está
                // prohibido: el interruptor se apaga y no responde.
                CompactToggle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 28
                    label: ShellLayout.shellBorderAllowed
                        ? "Filo de énfasis"
                        : (Theme.neonGlass
                            ? "Filo de énfasis (no en Neón)"
                            : (Theme.acuarela
                            ? "Filo de énfasis (no en Acuarela)"
                            : (Theme.tela || Theme.nebula || Theme.nevada
                            ? "Filo de énfasis (no en Tela, Nebulosa ni Nevada)"
                            : (Theme.crt
                            ? "Filo de énfasis (no en CRT)"
                            : (Theme.pixel
                            ? "Filo de énfasis (no en Pixel)"
                            : (Theme.comic
                                ? "Filo de énfasis (no en Cómic)"
                                : "Filo de énfasis (no en Liquid Glass)"))))))
                    value: ShellLayout.shellAccentBorder
                    available: ShellLayout.shellBorderAllowed
                    onToggled: ShellLayout.setShellBorder(!ShellLayout.shellBorder)
                }

                SegmentedChoice {
                    compact: true
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24
                    visible: ShellLayout.shellAccentBorder
                    options: root.shellBorderWidthRows
                    value: String(ShellLayout.shellBorderWidth)
                    onPicked: (key) => ShellLayout.setShellBorderWidth(parseFloat(key))
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: ShellLayout.shellAccentBorder

                    SegmentedChoice {
                        compact: true
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        options: root.shellBorderRows
                        value: ShellLayout.shellBorderCustomColor === ""
                            ? "accent" : "custom"
                        onPicked: (key) => {
                            if (key === "accent") {
                                ShellLayout.setShellBorderCustomColor("");
                            } else {
                                // Arranca en el color propio guardado o, si
                                // no hay, en el acento actual. El selector
                                // vive dentro del panel y sigue su tema.
                                borderColorPicker.open(
                                    ShellLayout.shellBorderCustomColor !== ""
                                        ? ShellLayout.shellBorderCustomColor
                                        : Theme.m3Primary);
                            }
                        }
                    }

                    // Muestra del color con el que se pinta el filo.
                    Rectangle {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 20
                        radius: ShellLayout.retroRadius(6)
                        color: Theme.shellOutlineColor
                        border.width: 1
                        border.color: Theme.m3OutlineVariant
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "Tinte"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }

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
                            Layout.preferredHeight: 28
                            radius: ShellLayout.retroRadius(10)
                            color: tintChip.on ? Theme.m3Primary : Theme.chipHover

                            Behavior on color {
                                ColorAnimation { duration: Theme.durFast }
                            }

                            Row {
                                anchors.centerIn: parent
                                spacing: 5

                                ConfigIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 13
                                    height: 13
                                    kind: tintChip.modelData.iconKind
                                    color: tintChip.on
                                        ? Theme.m3OnPrimary : Theme.textDim
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: tintChip.modelData.label
                                    color: tintChip.on ? Theme.m3OnPrimary : Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: tintChip.on
                                        ? Font.DemiBold : Font.Normal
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

            ConfigCard {
                id: appearanceCard

                x: 0
                y: 0
                width: root.leftColumnWidth
                height: root.appearanceHeight
                title: "Apariencia"
                subtitle: root.labelFor(root.styleRows, ThemeStyle.style)
                    + " · " + (ThemeStyle.autoStyle ? "Automático" : "Manual")
                iconKind: "palette"
                headerAction: modeSegmented

                // Veintitrés estilos: rejilla de 8 (8+8+7), para que las
                // paletitas no se achiquen ni pierdan forma al crecer.
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 8
                    columnSpacing: 6
                    rowSpacing: 6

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
                                anchors.margins: 8
                                spacing: 7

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
                                            margins: 7
                                        }
                                        width: parent.width * 0.6
                                        height: 7
                                        radius: ShellLayout.retroRadius(3.5)
                                        color: root.previewFor(row.modelData.key)
                                            .surfaceContainerHigh
                                    }

                                    Rectangle {
                                        anchors {
                                            bottom: parent.bottom
                                            left: parent.left
                                            margins: 7
                                        }
                                        width: parent.width * 0.34
                                        height: 8
                                        radius: ShellLayout.retroRadius(4)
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
                                    font.weight: row.current ? Font.DemiBold : Font.Normal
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

            ConfigCard {
                id: layoutCard

                x: 0
                y: root.appearanceHeight + root.dashboardGap
                width: root.leftColumnWidth
                height: root.layoutHeight
                title: "Barra y dock"
                subtitle: root.configuring === "dock"
                    ? "Dock: "
                        + root.labelFor(root.dockPositionRows, ShellLayout.dockPosition).toLowerCase()
                        + ", " + (root.dockAnchored ? "anclado" : "dinámico")
                    : (root.configuring === "barDock"
                        ? "Barra dock · "
                        : "Barra: ")
                        + root.labelFor(root.barPositionRows, ShellLayout.barPosition).toLowerCase()
                        + ", " + (ShellLayout.barAnchored ? "anclada" : "dinámica")
                iconKind: "layout"
                headerAction: targetSegmented

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // Vista previa del escritorio: la barra y el dock en su
                    // borde; la del elemento elegido se resalta.
                    Rectangle {
                        id: desktopPreview

                        Layout.preferredWidth: 170
                        Layout.preferredHeight: 150
                        Layout.alignment: Qt.AlignTop
                        radius: ShellLayout.retroRadius(14)
                        color: Theme.m3SurfaceContainer
                        clip: true

                        Rectangle {
                            id: previewSurface

                            anchors.fill: parent
                            anchors.margins: 5
                            radius: ShellLayout.retroRadius(10)
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop {
                                    position: 0.0
                                    color: Theme.m3SurfaceContainerHigh
                                }
                                GradientStop {
                                    position: 1.0
                                    color: Theme.m3SurfaceContainerHighest
                                }
                            }

                            Rectangle {
                                id: previewBar

                                readonly property bool horizontal:
                                    ShellLayout.barPosition === "top"
                                    || ShellLayout.barPosition === "bottom"

                                width: previewBar.horizontal
                                    ? previewSurface.width - 18
                                    : 12
                                height: previewBar.horizontal
                                    ? 12
                                    : previewSurface.height - 18
                                x: ShellLayout.barPosition === "left"
                                    ? 7
                                    : ShellLayout.barPosition === "right"
                                        ? previewSurface.width - width - 7
                                        : (previewSurface.width - width) / 2
                                y: ShellLayout.barPosition === "top"
                                    ? 7
                                    : ShellLayout.barPosition === "bottom"
                                        ? previewSurface.height - height - 7
                                        : (previewSurface.height - height) / 2
                                radius: ShellLayout.retroRadius(4)
                                color: Theme.m3Primary
                                opacity: root.configuring !== "dock" ? 1 : 0.45

                                Behavior on opacity {
                                    NumberAnimation { duration: Theme.durFast }
                                }
                            }

                            Rectangle {
                                id: previewDock

                                visible: !ShellLayout.barDockActive
                                readonly property bool horizontal:
                                    ShellLayout.dockPosition === "top"
                                    || ShellLayout.dockPosition === "bottom"

                                width: previewDock.horizontal ? 52 : 10
                                height: previewDock.horizontal ? 10 : 52
                                x: ShellLayout.dockPosition === "left"
                                    ? 7
                                    : ShellLayout.dockPosition === "right"
                                        ? previewSurface.width - width - 7
                                        : (previewSurface.width - width) / 2
                                y: ShellLayout.dockPosition === "top"
                                    ? 7
                                    : ShellLayout.dockPosition === "bottom"
                                        ? previewSurface.height - height - 7
                                        : (previewSurface.height - height) / 2
                                radius: ShellLayout.retroRadius(5)
                                color: Theme.m3OnSurface
                                opacity: root.configuring === "dock" ? 1 : 0.45

                                Behavior on opacity {
                                    NumberAnimation { duration: Theme.durFast }
                                }
                            }
                        }
                    }

                    // Controles del elemento elegido en el encabezado:
                    // etiqueta y control en la misma fila para que todos
                    // los ajustes quepan en el alto de la tarjeta.
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.preferredWidth: 46
                                text: "Modo"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                            }

                            SegmentedChoice {
                                Layout.fillWidth: true
                                height: 32
                                options: root.configuring !== "dock"
                                    ? root.barModeRows : root.dockModeRows
                                value: root.configuring !== "dock"
                                    ? (ShellLayout.effectiveBarAnchored ? "anchored" : "dynamic")
                                    : (root.dockAnchored ? "anchored" : "dynamic")
                                onPicked: (key) => {
                                    if (root.configuring !== "dock")
                                        ShellLayout.setBarAnchored(key === "anchored");
                                    else
                                        root.setDockAnchored(key === "anchored");
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.preferredWidth: 46
                                text: "Posición"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                            }

                            PositionPicker {
                                Layout.fillWidth: true
                                options: root.configuring !== "dock"
                                    ? root.barPositionRows : root.dockPositionRows
                                value: root.configuring !== "dock"
                                    ? ShellLayout.barPosition : ShellLayout.effectiveDockPosition
                                onPicked: (key) => {
                                    if (root.configuring !== "dock")
                                        ShellLayout.setBarPosition(key);
                                    else
                                        ShellLayout.setDockPosition(key);
                                }
                            }
                        }

                        // "A todo lo ancho": la barra horizontal cubre el
                        // monitor entero en vez de su fracción. Sólo aplica
                        // a la barra en los bordes superior o inferior. Al
                        // activarlo se elige el aire lateral (0/5/10/15/
                        // 20/30 px) en su propia fila, a todo el ancho del
                        // bloque, por si no se quiere de lado a lado.
                        CompactToggle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            visible: root.configuring !== "dock"
                                && (ShellLayout.barPosition === "top"
                                    || ShellLayout.barPosition === "bottom")
                            label: "A todo lo ancho"
                            value: ShellLayout.barWidth >= 0.999
                            onToggled: ShellLayout.setBarFullWidth(
                                !(ShellLayout.barWidth >= 0.999))
                        }

                        SegmentedChoice {
                            compact: true
                            Layout.fillWidth: true
                            Layout.preferredHeight: 24
                            visible: root.configuring !== "dock"
                                && (ShellLayout.barPosition === "top"
                                    || ShellLayout.barPosition === "bottom")
                                && ShellLayout.barFullWidth
                            options: root.fullWidthGapRows
                            value: String(ShellLayout.barFullWidthGap)
                            onPicked: (key) => ShellLayout.setBarFullWidthGap(
                                parseInt(key, 10))
                        }

                        // Cada pieza decide si se pega al filo o flota
                        // respecto a él, y con cuánto aire (5, 10 o 15 px).
                        // Sólo Cápsula y Retro pueden despegarse: Caparazón
                        // siempre nace pegada al filo. El selector de aire
                        // comparte fila con el toggle y sólo aparece al
                        // soltar la pieza del filo: la columna de controles
                        // es estrecha y no debe crecer en alto.
                        RowLayout {
                            id: attachRow
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            spacing: 6
                            visible: ShellLayout.shellCapsule

                            readonly property bool attached: root.configuring !== "dock"
                                ? ShellLayout.barAttachedToEdge
                                : ShellLayout.dockAttachedToEdge

                            CompactToggle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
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
                                Layout.preferredWidth: 84
                                Layout.preferredHeight: 24
                                visible: !attachRow.attached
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

                        // Aviso de las restricciones del Modo Marea mientras
                        // está activo: la barra va anclada arriba y el
                        // dock no puede ir arriba.
                        Text {
                            visible: ShellLayout.mareaActive
                            text: root.configuring !== "dock"
                                ? "En Modo Marea la barra va anclada arriba: la opción Dinámica está desactivada hasta desactivar el modo."
                                : "En Modo Marea el dock no puede ir arriba: ese borde es de la barra."
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }

                        // Máximo de apps en la tira de la Barra dock:
                        // automático (las que quepan, encogiendo iconos
                        // antes de esconder) o un tope fijo.
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: root.configuring === "barDock"

                            Text {
                                Layout.preferredWidth: 46
                                text: "Apps"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                            }

                            SegmentedChoice {
                                compact: true
                                Layout.fillWidth: true
                                Layout.preferredHeight: 24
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

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            CompactToggle {
                                Layout.fillWidth: true
                                label: "Principal"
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
                                label: "Secund."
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

            ConfigCard {
                id: shellCard

                x: root.rightColumnX
                y: styleCard.y + styleCard.height + root.dashboardGap
                width: root.rightColumnWidth
                height: Math.max(root.shellHeight, implicitHeight)
                title: "Shell"
                subtitle: root.labelFor(root.scaleRows, root.scaleValue)
                    + " · " + (root.soundsEnabled ? "sonidos" : "sin sonidos")
                iconKind: "scale"
                contentSpacing: 6

                readonly property bool upToDate:
                    UpdateStatus.loaded && UpdateStatus.repo !== ""
                    && UpdateStatus.state === "uptodate"
                readonly property bool hasProblem:
                    UpdateStatus.dirty || UpdateStatus.state === "error"
                readonly property bool canCheck: UpdateStatus.loaded
                    && UpdateStatus.repo !== ""
                    && !UpdateStatus.dirty
                    && UpdateStatus.state !== "updating"

                // Escala global: botones discretos en lugar de deslizador;
                // la shell sólo admite pasos conocidos. La cuadrícula
                // reparte el ancho de la tarjeta.
                GridLayout {
                    Layout.fillWidth: true
                    columns: 4
                    columnSpacing: 6
                    rowSpacing: 6

                    Repeater {
                        model: root.scaleRows

                        delegate: Rectangle {
                            id: scaleChip

                            required property var modelData

                            readonly property bool current:
                                root.scaleValue === scaleChip.modelData.key

                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: ShellLayout.retroRadius(12)
                            color: scaleChip.current
                                ? Theme.m3Primary
                                : Theme.chipHover

                            Behavior on color {
                                ColorAnimation { duration: Theme.durFast }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: scaleChip.modelData.label
                                color: scaleChip.current
                                    ? Theme.m3OnPrimary
                                    : Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: scaleChip.current
                                    ? Font.DemiBold
                                    : Font.Normal
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setScale(scaleChip.modelData.key)
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: "Se aplica al reiniciar la shell."
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // Indicador de estado: al día, problema o revisando.
                    Rectangle {
                        width: 26
                        height: 26
                        radius: ShellLayout.retroRadius(13)
                        color: shellCard.upToDate
                            ? Theme.m3Primary
                            : shellCard.hasProblem
                                ? Theme.m3ErrorContainer
                                : Theme.chipHover

                        Behavior on color {
                            ColorAnimation { duration: Theme.durFast }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: shellCard.upToDate
                                ? "✓"
                                : shellCard.hasProblem
                                    ? "!"
                                    : "…"
                            color: shellCard.upToDate
                                ? Theme.m3OnPrimary
                                : shellCard.hasProblem
                                    ? Theme.m3OnErrorContainer
                                    : Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.updateStatusText()
                        color: UpdateStatus.state === "error"
                            ? Theme.m3Error
                            : Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }

                    Rectangle {
                        id: updateButton

                        Layout.preferredWidth: updateLabel.implicitWidth + 24
                        height: 32
                        radius: ShellLayout.retroRadius(11)
                        color: UpdateStatus.pending && !UpdateStatus.dirty
                            ? Theme.m3Primary
                            : Theme.chipHover
                        opacity: shellCard.canCheck ? 1 : 0.6

                        Behavior on color {
                            ColorAnimation { duration: Theme.durFast }
                        }

                        Text {
                            id: updateLabel

                            anchors.centerIn: parent
                            text: UpdateStatus.pending && !UpdateStatus.dirty
                                ? "Actualizar ahora"
                                : UpdateStatus.state === "updating"
                                    ? "Actualizando…"
                                    : UpdateStatus.state === "checking"
                                        ? "Buscando…"
                                        : "Buscar"
                            color: UpdateStatus.pending && !UpdateStatus.dirty
                                ? Theme.m3OnPrimary
                                : Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: shellCard.canCheck
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (UpdateStatus.pending && !UpdateStatus.dirty)
                                    UpdateStatus.startUpdate();
                                else
                                    UpdateStatus.refresh();
                            }
                        }
                    }
                }

                // Sonidos de la shell: el interruptor vive junto a la
                // tarjeta de actualización; la nota enseña el tema activo.
                SettingSwitch {
                    Layout.fillWidth: true
                    compact: true
                    label: "Sonidos de eventos"
                    note: "Tema: " + root.soundTheme
                    value: root.soundsEnabled
                    onToggled: root.setSoundsEnabled(!root.soundsEnabled)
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

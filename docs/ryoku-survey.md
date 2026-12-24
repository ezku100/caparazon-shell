# Levantamiento de Ryoku para Caparazón-shell

Fecha: 2026-12-23
Repo analizado: `https://github.com/Ryoku-dev/ryoku` (`main`), commit
`e5fd360bd2a23f55ff7eadf6dfb46878d590ffec`, versión `2.0.8` («Hyperion»),
clonado en `/tmp/opencode/ryoku` con checkout disperso (los archivos de
`ryoku/assets/wallpapers`, `ryoku/shell/ipc` y otros blobs grandes no están
descargados; el código QML, docs, hub, stage, scripts y servicios sí).
Licencia de Ryoku: **GPL-3.0** (`LICENSE`).

Repo de Caparazón Shell analizado:
`/home/deck/Documents/GitHub/caparazon-shell`, commit base `7bac47d`
(«feat: touch, batería, notificaciones en barra, acento al arrancar y tema
KDE»), con el rebranding Caparazón ya visible en `README.md`, `FORK.md` y `NOTICE`
pero **sin features de Ryoku portadas todavía**.

> **Nota de estilos (2026-12-23):** los cuatro lenguajes de diseño de Ryoku
> (Lithic con cortes a 45°, Material, Adwaita y Fluent) se han reimplementado
> como perfiles visuales complementarios a los estilos de Ambxst en
> `theme/StyleProfiles.js` (ver `docs/style-references.md`), y la paleta desde
> el wallpaper se cubre con el motor de fondos (`theme/WallpaperSettings.qml`,
> `modules/wallpaper/`). Se mantiene el análisis original como levantamiento.

> **Nota del maestro (2026-12-23):** tras este levantamiento se portó la
> acción «Suspender» al menú de sesión de Caparazón (`modules/bar/PowerMenu.qml`,
> iconos en `BarIcons.js`) y se documentaron las inspiraciones en README; el
> resto de propuestas sigue pendiente y se lista como catálogo futuro.
>
> **Nota sobre cambios concurrentes en el árbol de trabajo:** durante la
> elaboración de este informe aparecieron cambios sin commitear en el árbol
> local (no tocados por este levantamiento) que implementan parte de las
> propuestas de `docs/ambxst-survey.md`: `modules/notifications/state_store.py`,
> persistencia de historial (50) y de `No molestar`/`Mantener despierto` en
> `shell.qml`, `actionsSupported: true` con acciones de la notificación viva en
> `NotificationHistory.qml`, WiFi con contraseña/olvidar y Bluetooth
> olvidar/emparejar en `QuickSettingsPanel.qml`/menús, mezclador por app y
> protección auditiva en `AudioDeviceMenu.qml`/`QuickSlider.qml`, y tests
> nuevos `tests/test_notification_persistence.py` y
> `tests/test_quick_settings_ambxst.py`. Las tablas de este informe marcan el
> estado respecto al **commit base** y anotan entre paréntesis lo que ya está
> iniciado en ese árbol concurrente; antes de implementar conviene verificar el
> estado real de esos archivos para no duplicar trabajo. Las propuestas de este
> informe son las funciones/patrones específicos de Ryoku y lo que aún falta.

Este informe es un levantamiento de **ideas, funciones y patrones de UX**.
Aunque Ryoku y Caparazón son GPL-3.0, **no se copia código literal de Ryoku**:
cualquier adopción debe reimplementarse con QML básico, los tokens de
`theme/Theme.qml`, los componentes de `modules/secondmenu/` y la arquitectura
de Caparazón (el CLI `caparazon-wm` como único escritor del sistema).

Alcance revisado en Ryoku: `README.md`, `AGENTS.md`, `docs/{ryoku,launcher,
bar,sidebars,subshells,hub,stage,power,performance,gamebar,plugins,store,
theming,ui-ux,ryogami,vault,profiles,dictation}.md`; `ryoku/shell/quickshell/
shell/{ShellBody.qml,shell.qml,services/*,modules/{bar,notifications,osd,
desktop,launcher,clipboard,sidebar,stage,gamebar,kit,ask,capture,power,
polkit,phone,dictation},subshells/{orpheus,kairos}}`; `ryoku/shell/quickshell/
ryoshot/*`; `ryoku/hub/quickshell/{registry,schema,pages,components}`;
`ryoku/shell/quickshell/stage/{services/notes,scripts/notes}`;
`ryoku/lockscreen/*`; `ryoku/shell/scripts/*`.

Alcance revisado en Caparazón Shell: `docs/ambxst-survey.md`, `DESIGN.md`,
`README.md`, `shell.qml`, `theme/*`, `modules/{bar,secondmenu,appmenu,dock,
music,profile,icons}/*`, `integration/bin/caparazon-wm.py`,
`integration/bin/caparazon-shell-ipc.sh`, `packaging/*`, `tests/*`, y
comprobaciones de solo lectura en el host con `flatpak-spawn --host`.

---

## 1. Resumen ejecutivo

Ryoku es una shell Quickshell muy completa para Hyprland/niri con daemon Go
propio (`ryoku-shell`), dos subshells (`Orpheus` y `Kairos`), hub de ajustes
con búsqueda sobre ~974 filas en 52 páginas, 10 widgets de escritorio + widgets
de terceros, lanzador con 11 proveedores, paleta de portapapeles con imágenes y
OCR, `ryoshot` (captura/anotación/beautify/OCR/color/grabación), OSDs pasivos,
notificaciones con acciones y agrupación, modo juego y un marco de plugins.
Su valor para Caparazón **no es su arquitectura** (daemon Go, Hyprland/niri,
Licencias/Store, wallpapers propios), sino su **catálogo de UX y funciones**
que se puede reimplementar de forma ligera sobre Quickshell + KDE Plasma.

Los huecos de Caparazón que Ryoku ilumina mejor, ordenados por valor/riesgo para
ROG Ally táctil y SteamOS:

| # | Oportunidad | Estado actual en Caparazón (base Caparazón) | Esfuerzo | Impacto |
|---|---|---|---|---|
| 1 | **Centro de notificaciones completo**: toasts overlay pasivos independientes de la barra, acciones y acción por defecto, agrupación por app, historial persistente, DND persistente, imágenes y sonidos por evento | **PARCIAL** (chip en barra; historial en memoria de 30; DND en memoria; sin acciones, sin agrupación, sin overlay) | Medio | Muy alto |
| 2 | **Centro de Configs con búsqueda, categorías y cambios con Deshacer**: catálogo de filas, búsqueda con sinónimos/acentos, salto a la tarjeta/fila, reset, estado de escritura | **NO EXISTE** (5 tarjetas en `ShellConfigPanel.qml`, sin buscador ni undos; Niri configs aparte) | Medio | Alto |
| 3 | **Configs rápidas táctiles y completas + personalización**: WiFi con contraseña/oculta/olvidar, BT olvidar/confiar, mezclador por app, brillo por monitor, bloques ocultos/reordenables, micrófono apagado, modo juego | **PARCIAL** (WiFi/BT básicos, solo dispositivos de audio, brillo global, rejilla fija, DND/Despierto en memoria) | Medio | Alto |
| 4 | **Widgets de escritorio con modo edición táctil**: reloj, progreso del día, notas, clima, stats, música, calendario; arrastrar/escalar/bloquear/ajustar por monitor | **NO EXISTE** (solo `DesktopVisualizer` de audio en capa Bottom) | Medio | Alto |
| 5 | **Notas rápidas**: panel con lista/búsqueda/editor y widget de escritorio, archivos Markdown + índice, autoguardado | **NO EXISTE** | Medio | Medio-Alto |
| 6 | **Lanzador ampliado**: proveedores de acciones del sistema, búsqueda web con `!bangs`, ventanas, medios, snippets/quicklinks, `qalc`, archivos con `fd`, vista de detalle | **PARCIAL** (apps/emojis/portapapeles/calculadora JS/archivos con `find`; sin acciones/web/ventanas/medios/snippets) | Medio-Alto | Alto |
| 7 | **Portapapeles enriquecido**: imágenes/archivos, fijar, alias, borrar con deshacer, búsqueda por palabras, vista previa, OCR opcional | **PARCIAL** (40 entradas solo texto; limpiar todo; sin fijar/alias/borrar/imágenes/OCR) | Medio | Medio-Alto |
| 8 | **Escenas/perfiles de escritorio** (sin importar estilos de terceros): guardar/aplicar paleta, barra/dock, escala, música, widgets, toggles; escenas integradas «ROG Ally», «Escritorio», «Ahorro» | **NO EXISTE** (solo 5 estilos de color + ajustes sueltos) | Medio | Medio-Alto |
| 9 | **Rendimiento, Modo juego, energía y suspensión**: persistir `quickState`, modo juego (DND + perfil + pausa de visualizador/sondeo), pausa al ocultar/dormir, hook `PrepareForSleep`, umbrales de batería configurables + acciones, «Suspender» en PowerMenu | **PARCIAL** (perfil energético y batería/anillo/tiempo ya existen; resto no) | Medio | Alto en ROG Ally/SteamOS |
| 10 | **OSDs de feedback + herramientas de captura**: OSD pasivo de volumen/mic/brillo/teclado/bloqueo, indicador de grabación, acciones post-captura/grabación, OCR con Spectacle+tesseract y selector de color con captura+Spectacle | **PARCIAL/NO EXISTE** (captura/grabación base con Spectacle/GSR y opciones; sin OSD, OCR, color, acciones ni anotación) | Medio | Medio-Alto |

Nota sobre solapamientos con `docs/ambxst-survey.md`: varias oportunidades
coinciden (toasts/acciones/historial, DND/Despierto persistente, umbral de
batería, suspensión, notas, presets, portapapeles, OCR). Ryoku **aporta
detalles concretos** que matizan esas propuestas: reglas de TTL/DND crítico,
dedupe por contenido, conservación de copias cuando la app cierra su propia
notificación, agrupación por app en las vistas, búsqueda de Configs con
esquema/sinónimos/undo, widgets de escritorio con editor táctil, mezclador por
app, brillo por monitor, OSD pasivo, lanzador por proveedores y `qalc`/`fd`.
No se debe duplicar esfuerzo: conviene implementar una sola vez el centro de
notificaciones y reutilizarlo en batería, captura, grabación, OCR y
herramientas.

---

## 2. Arquitectura de Ryoku y qué no se porta tal cual

| Capa de Ryoku | Qué hace | Relevancia para Caparazón / SteamOS |
|---|---|---|
| QML/Quickshell (`ryoku/shell/quickshell/shell`, ~1420 archivos, 1107 QML) | `ShellBody.qml` monta por pantalla barras/subsell, launcher, notificaciones, OSD, widgets de escritorio, stage, game bar, etc.; `shell.qml` es una entrada mínima. | Se reutilizan **patrones** (PanelWindow overlay pasivo, `mask` por Region, `Variants` por pantalla, servicios con refresco bajo demanda, loaders perezosos), no la estructura completa. |
| Daemon Go `ryoku-shell` + CLI `ryoku` | IPC JSON por socket; centraliza notificaciones, portapapeles, red/BlueZ, audio, batería, wallpaper, OSD, grabación, root, setting store | **NO APLICA** como daemon nuevo. En Caparazón el equivalente es `integration/bin/caparazon-wm.py` + servicios QML de Quickshell (`Notifications`, `Pipewire`, `Networking`, `Bluetooth`, `UPower`, `Mpris`, `Networking`). |
| Configuración reactiva `shell.json` + adaptadores | `services/Config.qml` mantiene defaults canónicos; Settings escribe por el daemon y las superficies se actualizan en vivo sin reiniciar; archivos por dominio (`widgets.json`, `launcher.json`, `performance.json`, `flags.json`, `capture.json`, etc.) | Caparazón ya usa JSON por dominio (`style.json`, `sound.json`, `music-panel.json`, `meters.json`, `dock.json`, etc.). Adoptar **un único escritor validado** vía `caparazon-wm` (no `FileView.writeAdapter` en QML) y defaults tolerantes a archivos viejos/incompletos. |
| `ryogami` (wallpaper: biblioteca, workspace, video, Wallpaper Engine, transiciones, depth/parallax/spatial) | Dueño del fondo, paleta matugen, escenas Stage, modelos ML `rembg`/Depth Anything | **NO APLICA**. KDE Plasma/KWin es dueño del wallpaper, escritorios y efectos; no portar Stage 3D, wallpapers animados, modelos ML ni selector de fondos. |
| `ryostore` / subshells / bar styles de terceros | Catálogo firmado de paquetes, rices, temas, plugins, iconos, perfiles; `Shells.qml` carga escenas y contribuciones | **NO APLICA** como tienda/gestor de paquetes. Caparazón es un fork inmutable en SteamOS y debe conservar su base MambaNegra/Nothing; sí se puede adoptar la idea de **escenas/presets locales** sin código de terceros. |
| `ryoku/hub` (Ryoku Settings) | App Quickshell independiente (`FloatingWindow`), 52 páginas de registro, 50 esquemas con 974 filas, búsqueda indexada, undo, previsualizaciones, escritura por `Changes.qml` | Se adapta el **patrón** dentro del `SecondMenu` de Caparazón (no una app/ventana nueva): catálogo de filas buscable + tarjetas existentes. No importar Lithic ni los 4 estilos. |
| Sistema de diseño (`Lithic/Material/Adwaita/Fluent`, tokens, `CutRect`, kanji, placas) | Cuatro lenguajes de diseño y 3 fuentes de color; todos los componentes leen roles | **NO APLICA** como estilo. Caparazón mantiene sus 5 paletas (`material`, `oled`, `perla`, `ghost`, `mamba-negra`), `Theme.qml`, radios 16/12, superficies opacas, `Noto Sans Display` y su regla de **no usar `QtQuick.Controls`**. |
| `ryoshot` (proceso Quickshell aparte) | Barra de captura/anotación/beautify/OCR/color/grabación | Se toman funciones concretas (OCR, acciones de notificación, selector de color, feedback de grabación) usando **Spectacle** y QML de Caparazón; no `grim/slurp/hyprpicker` ni `wlr-screencopy`. |
| Notas (`stage/services/NotesService.qml`, `stage/services/notes/*`) | Store de notas en bloques, Markdown, búsqueda, revisiones, exportación, Keep import, sync Google Drive | Se toma la idea y el contrato de archivo/índice; para Caparazón se propone una versión ligera Markdown + widget, con escritura por script Python. |
| Dictado, Phone, AI/Agentes, Kit/Bots | Whisper/Parakeet local, KDE Connect + scrcpy, asistentes/automatización, manual con devtools | Opcionales y de alto esfuerzo; fuera del alcance inicial de Caparazón. No portar clientes de IA ni bots. |
| Lockscreen `qylock` + SDDM + PAM | Bloqueo de sesión, huella, llave de seguridad, face unlock, greeter | **NO APLICA**. KDE Plasma/SteamOS ya bloquean la sesión, gestionan PAM y el greeter; duplicarlo puede romper el bloqueo. |
| Plugins (`Ryoku.PluginKit`, manifiestos, 4 hosts) y `ryopins` | Widgets de usuario, popouts, glyphs de barra, tarjetas de sidebar; ventana de capturas fijadas | **NO EXISTE/NO PRIORITARIO** en Caparazón. Un sistema de plugins seguro (validación, permisos, red declarada) es alto esfuerzo y riesgo; posponer. |

### Reglas de adaptación para Caparazón (obligatorias)

1. **Sin copia literal de Ryoku**; reimplementar con QML básico, componentes
   existentes de `modules/secondmenu/` y tokens de `theme/Theme.qml`.
2. **QML no escribe archivos ni habla con el sistema**: las lecturas pueden ir
   por `FileView`/`Quickshell` (con `watchChanges`), pero toda escritura,
   migración o proceso externo va por `caparazon-wm` o un script Python
   invocado con `Process`, con escritura atómica (`tmp` + `rename`) y bloqueo.
3. **No añadir daemon Go ni dependencias de root**: todo en espacio de usuario
   (`~/.config/caparazon*`, `~/.cache/caparazon*`, `~/.local/share`), coherente
   con SteamOS inmutable.
4. **No duplicar lo que ya es de KDE/Plasma**: wallpaper, bloqueo/PAM, atajos
   globales, iconos de escritorio, composición/efectos de ventana, idle/lid/
   botón de encendido, configuración de pantallas, OSD global del sistema (salvo
   decisión explícita y acotada).
5. **Mantener el estilo Caparazón**: superficies opacas (`m3Surface`,
   `Theme.chip`, `m3SurfaceContainer*`), selección `m3Primary`/`m3OnPrimary`,
   radio `Theme.radius` (16) y 12 en segmentos, tipografía `Noto Sans Display`
   (11/13/15/16), animaciones `Theme.durFast`/`Theme.dur`, sombras con
   `MultiEffect` ya usadas en barra/menús, **sin `QtQuick.Controls`** y sin
   transparencias nuevas. Nada de `CutRect`/kanji decorativos de Lithic.
6. **Táctil ROG Ally**: objetivos de 44–48 px en acciones, botones y listas
   nuevas; pulsación larga y deslizamiento como alternativas al hover/clic
   derecho; `preventStealing: true` en sliders dentro de `Flickable`; textos
   con elipsis; no depender de rueda del ratón; respetar
   `Theme.barHotEdge`/`dockHotEdge`/`touchRevealHold` existentes.
7. **Multi-monitor y auto-ocultado**: usar `ShellLayout.primaryScreen`,
   `Variants { model: Quickshell.screens }`, la pantalla activa/foco y los
   márgenes de barra/dock; nunca `screens[0]` fijo; las superficies overlay no
   deben reservar espacio ni robar foco.
8. **Hot reload y estado**: archivos JSON vigilados con `FileView` y defaults
   tolerantes a archivos viejos/incompletos; no bloquear la UI por procesos;
   cargar superficies pesadas solo al abrir y liberarlas al cerrar.

---

## 3. Inventario y cruce por dominio

Estados usados: **YA EXISTE**, **PARCIAL**, **NO EXISTE**, **NO APLICA**.
«Caparazón» = estado actual del repo local (base Caparazón + rebranding en curso).

### 3.1 Barra, estilos de barra, subshells y dock

| Función/patrón de Ryoku | Evidencia en Ryoku | Estado en Caparazón | Evidencia / nota en Caparazón |
|---|---|---|---|
| Barra flotante configurable (posición, orientación, dinámica/anclada, auto-ocultado inteligente, revelar por toque) | `subshells/orpheus` (`span`, `form`, `autoHide`, `hoverOpen`), `services/ShellState`, `docs/bar.md` | **YA EXISTE** | `modules/bar/Bar.qml`, `BarSmartHide.js`, `theme/Theme.qml` (hot edges 16 px, `touchRevealHold: 6000`), `ShellConfigPanel.qml` (arriba/abajo/izquierda/derecha, dinámico/anclado, por monitor), `tests/test_touch_controls.py`. |
| Módulos de barra fijos y bien integrados | Orpheus Registry (21 módulos: logo, workspaces, ventana, voz, media, clima, sysmon, teclado, actividad, AI, phone, VPN, updates, tray, notificaciones, controles, batería, reloj, acciones, apps, poder) con 3 carriles + ocultos | **YA EXISTE (base)** / **PARCIAL** en configuración | Caparazón tiene reloj, pager kanji, ventana activa, media chip, anillos, red, BT, batería, perfil, volumen, micrófono, tray plegable, notificaciones, lanzador, ajustes, sesión. Solo se ocultan anillos desde la barra (`hiddenMeters`) y el tray se pliega; no hay editor general de módulos. |
| Editor visual de barra (arrastrar módulos entre carriles, ocultar, reordenar) | `subshells/orpheus/qml/settings/pages/LayoutPage.qml`, `ModulesPage.qml`; `docs/subshells.md` | **NO EXISTE** | La disposición es fija en `Bar.qml`; se puede ofrecer más adelante un editor de visibilidad/orden sin importar el diseño Orpheus. |
| Estilos/subshells completos e intercambiables (Orpheus líquido, Kairos isla, QS Bar, Ricelin, Dynamic Island, etc.) y mezcla de piezas | `subshells/`, `docs/subshells.md`, `services/Shells.qml`, `docs/store.md` | **NO APLICA** como estilo | Caparazón debe conservar su barra flotante Material/Nothing y sus 5 paletas. No importar Lithic/Kairos/Orpheus ni QML de terceros. Sí adoptar «escenas» de configuración (ver Top 8). |
| Barra Orpheus consciente de música (borde que ondula con espectro, drops, gain/depth/feel, cover girando) | `subshells/orpheus/qml/Scene.qml`, `qml/modules/Media.qml`, `settings/pages/SoundPage.qml` | **PARCIAL** | Caparazón tiene `MediaChip`, `Spectrum`, `MareaVisualizer`, `DesktopVisualizer`; no hace ondular la barra. Es estética de Ryoku; **no copiar**. |
| Indicador de grabación persistente en barra (drop con fase, tiempo, audio, pausa/stop, clic abre página, clic derecho detiene) | `subshells/orpheus/qml/Scene.qml` (`recordDrop`), `modules/bar/RecordingHost.qml`, `RecordIsland.qml`; `services/Recorder.qml` | **PARCIAL** | Caparazón muestra temporizador de grabación dentro del reloj (`Clock.qml`, `captureMode`) y tile de grabación en Configs rápidas; no hay indicador global con pausa/stop ni clic a opciones. Buen patrón para Top 10. |
| OSD/notificaciones creciendo dentro de la píldora de Kairos | `subshells/kairos/qml/components/{Island,HeadsUp,IslandOsd}.qml`, `qml/quicksettings/*` | **NO APLICA** como barra | Patrón aplicable a OSD pasivo y toasts táctiles (Top 1 y 10), no a la forma de isla. |
| Dock: anclados + apps abiertas agrupadas, contador, menú contextual, abrir nueva ventana, anclar/desanclar, cerrar | `services/Dock.qml`, `modules/dock/{DockMenu,DockItem,DockMedia}.qml`, `docs/subshells.md` | **YA EXISTE** | `modules/dock/{Dock,DockApp,DockMenu,MusicWidget}.qml`, `DockEntries.js`, menú de app con abrir nueva ventana/anclar/cerrar. |
| Dock: auto-ocultado inteligente, 4 bordes, vertical con tarjeta de música, revelar por toque | `services/Dock.qml` (`edge`, `edgeGap`, `autohide`, `revealOnEmpty`, `size`), `modules/dock/DockSurface.qml` | **YA EXISTE** | `Dock.qml`, `DockSmartHide.js`, `PositionPicker.qml`, `MusicWidget.qml`, `tests/test_touch_controls.py` (pulsación larga, reveal táctil, sliders). |
| Dock: tamaño, magnificación, etiquetas, vistas previas de ventana, estilos de dock de tienda | `services/Dock.qml` (`size`, `magnify`, `labels`, `windowPreviews`, `style`, `frost`, `shadow`) | **PARCIAL / NO EXISTE** | Caparazón no tiene tamaño/magnificación/etiquetas/vistas previas configurables ni diseños de dock. Para táctil no priorizar hover/magnify; sí podría añadirse tamaño/etiquetas opcionales. Los diseños de tienda **NO APLICAN**. |
| Fondo/escritorio con widgets y dock compartiendo una capa inferior | `modules/desktop/Desktop.qml` (Bottom), `WallpaperFramedPlane` | **NO APLICA** (wallpaper) / **PARCIAL** (capa) | Caparazón ya usa `WlrLayer.Bottom` en `DesktopVisualizer.qml`: sirve de base para widgets (Top 4), sin tocar el wallpaper de KDE. |

### 3.2 Menú central / lanzador

| Función/patrón de Ryoku | Evidencia en Ryoku | Estado en Caparazón | Evidencia / nota en Caparazón |
|---|---|---|---|
| Búsqueda de apps con categorías, frecuencia de uso, acciones `.desktop`, ocultar apps, fijar | `modules/launcher/shared/providers/apps/Apps.qml`, `appactions.js`; `subshells/orpheus/qml/launcher/Engine.qml` | **YA EXISTE** | `AppMenu.qml` (rail de categorías, uso en `~/.config/caparazon/appmenu.json`, recientes, acciones `.desktop`, ocultar en `hidden-apps.json`, `Ctrl+H`), `AppMenuLogic.js`, `AppTile.qml`. |
| Panel de detalle de app (icono, descripción, acciones, ventanas abiertas, mini-reproductor) | `subshells/orpheus/qml/launcher/Lead*.qml` (`LeadApp`, `LeadGeneric`, `LeadMedia`, `LeadCalc`, `LeadFile`, `LeadWeb`, `LeadWindow`) | **PARCIAL** | `AppMenu.qml` tiene vista lista + panel de detalle para apps (`appDetail`, acciones, resumen de uso), pero no para resultados de archivos/acciones/web/portapapeles. |
| Arquitectura de proveedores desacoplados (`Provider`/`Dispatcher`, prefijos, async, debounce, caché, ranking) | `modules/launcher/shared/providers/*`, `shared/Singletons/Dispatcher.qml`, `shared/lib/{dispatch,results,fuzzy}.js` | **NO EXISTE** | La búsqueda de `AppMenu.qml` es monolítica con `parseQuery` y ramas por ámbito; no hay registro de proveedores ni ranking unificado. |
| Calculadora con `qalc` (unidades, monedas, natural) y fallback Python seguro | `shared/providers/calc/Calc.qml`, `ryoku/shell/scripts/ryoku-cmd-calc` | **PARCIAL** | `modules/appmenu/Calculator.js` evalúa aritmética en JS sin `eval`; no unidades/monedas. En el host **`qalc` está instalado** (`/usr/bin/qalc`), fácil de integrar como proveedor async con fallback JS. |
| Búsqueda de archivos con `fd` y ámbitos (`/file`, `/folder`, `/image`, `/video`) + recientes | `shared/providers/find/Find.qml`, `recent/Recent.qml`, `docs/launcher.md` | **PARCIAL** | `AppMenu.qml` busca con `find "$HOME" -maxdepth 4` y debounce de 2 s (lento); solo archivos (`/`). En el host **`fd` está instalado** (`/usr/bin/fd`); faltan recientes y ámbitos por tipo. |
| Acciones del sistema (`/`): bloquear, portapapeles, panel de control, cafeína, modo juego, espejo, wallpaper, luz nocturna, captura, grabación, selector de color, OCR, QR, Lens, transporte multimedia, canción, visualizador, ajustes, atajos, recargar | `shared/providers/actions/Actions.qml`, `catalog.js` | **NO EXISTE** | Caparazón no tiene catálogo de acciones en el buscador; solo acciones de apps. Ojo: en Caparazón `/` ya está asignado a archivos; usar otro prefijo (p. ej. `!` o `:`). |
| Búsqueda web con `?`, `!bangs`, instant answer DDG, apertura en navegador | `shared/providers/web/Web.qml`, `engines.js`, `ddg.js` | **NO EXISTE** | No hay búsqueda web en el lanzador; `xdg-open` está disponible. Añadir con prefijo nuevo y privacidad explícita. |
| Cambiador de ventanas abiertas (enfocar; memoria PSS; matar programa con doble pulsación) | `shared/providers/windows/Windows.qml`, `LeadWindow.qml`, `subshells/orpheus/qml/launcher/Lead.qml` | **PARCIAL / NO EXISTE** | Caparazón ya tiene `ActiveWindowService.windows` y acciones KWin para el dock, pero el lanzador no lista ventanas ni permite enfocarlas; «matar» es riesgoso y no prioritario. |
| Proveedor MPRIS (now-playing + transporte si la consulta menciona medios) | `shared/providers/media/mpris/Mpris.qml`, `LeadMedia.qml` | **PARCIAL** | `MusicPanel.qml`/`MediaChip.qml` controlan MPRIS; no hay filas de medios en el buscador. Fácil de añadir reutilizando la lógica existente. |
| Snippets y quicklinks JSON (`{date}`, `{clipboard}`, `{selection}`, `{cursor}`, `{query}`) | `shared/providers/snippets/Snippets.qml`, `placeholders.js` | **NO EXISTE** | No hay expansión de texto ni accesos rápidos configurables. |
| Scripts de usuario protocolo rofi-script/dmenu | `shared/providers/script/Script.qml`, `lib/rofiscript.js` | **NO EXISTE** | Opcional; implica ejecutar scripts del usuario. No prioritario y revisar seguridad si se añade. |
| Entradas propias del usuario en el lanzador (comandos, scripts, URLs) y ajustes de lanzador (favoritos, secciones, grid, ocultos) | `hub/pages/Launcher.qml`, `schema/launcher.js`, `components/launcher/*` | **PARCIAL / NO EXISTE** | Caparazón tiene ocultar apps y ancladas al dock; no tiene entradas propias ni UI de Configs del lanzador. |
| Paquetes (`gpk`), radio Internet (`@`), scripts, variantes Main/Hero/OkShell/Orpheus/Kairos | `providers/packages`, `radio`, `subshells/orpheus/qml/launcher`, `catalog.json`, `docs/launcher.md` | **NO APLICA / NO PRIORITARIO** | `gpk` no está en el host y SteamOS es inmutable; radio/YouTube requiere `mpv`/`yt-dlp` y red; las variantes de diseño no se portan. |
| Navegación con teclado, selección con ratón sin conflicto, contador de resultados, fila numerada, `Alt+1..9` | `utils/fuzzy.js`, `Engine.qml`, `InputMode.js` (Caparazón) | **YA EXISTE (base)** | Caparazón tiene `InputMode.js` (cursor ratón/teclado), flechas/Enter/Esc, historial, búsqueda por ámbitos. Faltan atajos numéricos y acciones rápidas de teclado. |

Nota de precisión sobre Ryoku: `docs/launcher.md` menciona un proveedor de
portapapeles con prefijo `;`, pero en el árbol revisado **no existe**
`shared/providers/clipboard`; el portapapeles es una paleta independiente
(`Super+V`, `modules/clipboard/`) y el lanzador tiene una acción para abrirla.

### 3.3 Notificaciones y sonidos

| Función/patrón de Ryoku | Evidencia en Ryoku | Estado en Caparazón | Evidencia / nota en Caparazón |
|---|---|---|---|
| Columna de toasts overlay independiente de la barra, pasiva, sin foco, sin reservar espacio, `mask` solo sobre tarjetas, posiciones Left/Right/Center/BottomRight, multi-monitor | `modules/notifications/NotificationPopups.qml`, `NotificationColumn.qml`, `docs/sidebars.md` | **NO EXISTE** | `shell.qml`: `NotificationServer` + chip en `modules/bar/NotificationChip.qml`; si la barra está auto-oculta, `Bar.qml` la revela para mostrar el chip. `Clock.qml` tiene toast inline solo para captura/grabación. `tests/test_notification_bar.py` confirma que no hay overlay aparte. |
| Tarjeta compacta/expandible: cuerpo a 2 líneas, expandir al pulsar, acciones siempre visibles, imagen adjunta/icono/fallback | `NotificationCard.qml`, `NotificationLook.qml`, `designs/*Notification.qml` | **PARCIAL** | `NotificationChip.qml` limpia HTML y resuelve icono/imagen como icono; historial guarda `image` pero no lo pinta como miniatura. No hay expansión ni acciones. |
| Acciones de notificación (botones por acción; acción `default` como botón «abrir») | `NotificationCard.qml` (`visibleActions`, `defaultAction`, `invoke()`), `components/Notification.js` (Kairos) | **PARCIAL (árbol de trabajo)** | Base `7bac47d`: no existía. En cambios concurrentes: `NotificationServer` ya declara `actionsSupported: true`; `shell.qml` guarda acciones e invoca las de la notificación viva; `NotificationHistory.qml` pinta botones solo para la activa. Faltan acciones en toast overlay (no hay overlay), distinguir `default` como botón «abrir», acciones para notificaciones cerradas (solo metadatos) y acciones internas de batería/captura/OCR. |
| Reglas de duración: crítico o `expire_timeout=0` persiste; `-1` usa duración global (5 s); `>0` usa `min(global, valor)`; dedupe por id o por contenido app+summary+body; pausa al hover; descarte con clic/cierre/deslizamiento | `services/Notifs.qml` (`popupTtl`, `addPopup`, `sameContent`, `popupReaper`), `NotificationCard.qml`, Kairos `HeadsUp.qml` | **PARCIAL** | Caparazón descarta todas las anteriores al llegar una nueva (`shell.qml` bucle `dismiss()`), chip con `expireTimer` fijo que no se pausa al hover (solo en `NotificationChip.qml`), sin swipe ni dedupe por contenido. |
| Historial en `inbox` con copias de notificaciones que el emisor cerró (navegadores/chats), límite 100, limpieza, sin transitorios; **en memoria**, no persiste entre reinicios | `services/Notifs.qml` (`kept`, `keepsClosed`, `keepClosed`, `trimHistory`), `subshells/orpheus/qml/cards/NotificationsCard.qml` | **PARCIAL (árbol de trabajo)** | Base: `ListModel` de 30 en memoria, sin urgencia/acciones. En cambios concurrentes: `state_store.py` persiste 50 entradas en `notifications.json` con cuerpo limpio, urgencia, timestamp y acciones, dedupe 60 s y escritura atómica; `shell.qml` las recarga/combina. Faltan copias de notificaciones cerradas por el emisor, agrupación por app, miniaturas de imagen, `replaceKey`/prioridad y que las acciones sean invocables tras cerrar la notificación (solo se guardan como metadatos). |
| Agrupación por app en las vistas (máx. 3/5 visibles + «Mostrar N más»), contador, icono; expansión por app | `NotificationsCard.qml` (Orpheus), `subshells/kairos/qml/quicksettings/NotificationList.qml` | **PARCIAL** | `NotificationHistory.qml` es lista plana colapsada a 2 con «Ver N más» global; no agrupa por app. El modelo central de Ryoku tampoco agrupa: agrupan las vistas. |
| DND propiedad de la shell, persistente en `flags.json`, opción «alertas críticas atraviesan DND» (por defecto sí; Game Mode las retiene igual) y marca de no leídas | `services/Flags.qml`, `Notifs.qml` (`dnd`, `gameMode`, `criticalPassesDnd`, `heldByDnd`), `schema/notifications.js`, `SidebarState`/`Kairos` | **PARCIAL (árbol de trabajo)** | Base: `quickState.doNotDisturb` en memoria. En cambios concurrentes: `quick.json` persiste `No molestar` y `Mantener despierto` con `state_store.py` (escritura atómica + lock). Siguen faltando: opción «críticas atraviesan DND», Game Mode que retenga críticas, marca de no leídas y persistencia de otras flags (Modo juego, `keepAwakeSince`). |
| Sonidos de notificación: propios cues por evento (`notification`, `notification-critical`), habilitar/archivo/volumen, sonidos de cargador/batería/USB/obturador/teclas/voz | `schema/sounds.js`, `pages/Sounds.qml`, `services/Notifs.qml` (`chime`), `docs/power.md` | **PARCIAL / YA EXISTE (base superior en temas KDE)** | Caparazón ya tiene `sound.json` (enabled + notificationVolume), `scripts/playsound.sh` con temas XDG/KDE, `NotificationSoundSettings.qml` (volumen) y sonidos de eventos (volumen, actualización, error). Faltan toggles/archivo por evento y sonidos de cargador/batería llena/USB; Ryoku personaliza archivo por cue. |
| Ajustes de notificaciones: imágenes on/off, DND, críticas atraviesan DND, notificación de prueba, diseño de tarjeta/OSD | `hub/pages/Notifications.qml`, `schema/notifications.js` | **NO EXISTE** | Caparazón no tiene tarjeta de Configs para notificaciones ni botón de prueba. No portar el selector de diseños Lithic/Material; mantener MambaNegra/Nothing. |
| Notificación de grabación/captura con acciones («Abrir», «Mostrar carpeta», «Copiar ruta»), esperando la acción | `ryoku/shell/scripts/ryoku-cmd-recording-saved` (`notify-send --action=...`), `docs/sidebars.md` | **PARCIAL** | Caparazón muestra toast efímero en `Clock.qml` con ruta clicable (`caparazon-wm open`) para captura/grabación, sin historial ni acciones. `BatteryAlertService.qml` usa `notify-send`/`gdbus` sin acciones. |

### 3.4 OSDs y feedback en pantalla

| Función/patrón de Ryoku | Evidencia en Ryoku | Estado en Caparazón | Evidencia / nota en Caparazón |
|---|---|---|---|
| OSD pasivo por salida y tipo (volumen, micrófono, brillo, teclado, bloqueo), `PanelWindow` overlay sin foco ni máscara, placement top/bottom/left/right + gap, ventana mapeada solo al disparar, gracia de arranque 700 ms, preview IPC | `modules/osd/{OsdWindow,OsdLook,OsdSource}.qml`, `services/OsdFeed.qml`, `docs/sidebars.md` | **NO EXISTE** (Caparazón) / **NO APLICA** duplicar el OSD global de KDE | Caparazón no tiene OSD propio. KDE Plasma muestra sus OSD de volumen/brillo; si se añade OSD de Caparazón debe dispararse solo para cambios hechos desde Caparazón (sliders/botones) o tras un toggle explícito, para no duplicar. Patrón útil para feedback táctil consistente (Top 10). |
| OSD con volumen >100 % resaltado, iconos por nivel/mute, valor numérico, barra/onda; 4 diseños (Lithic/Material/Adwaita/Fluent) | `OsdSource.qml` (`over`, `maxValue` 1.5 con `audio.boost`), `designs/{Lithic,Material,Adwaita,Fluent}Osd.qml` | **NO EXISTE** | Volumen hasta 150 % ya existe en `QuickSlider.qml`/`QuickSettingsPanel.qml` (tramo de exceso marcado). No portar diseños; usar Theme y `Theme.radius`. |
| OSD de layout de teclado y bloqueo (Caps/Num/Win/Fn/Scroll) | `services/OsdFeed.qml` (`showLock`, `keyboardRequested`), `services/LockKeys.qml` | **NO EXISTE** | Caparazón tiene panel de layout solo para niri (`KeyboardLayoutPanel.qml`); no OSD de bloqueo. Opcional/bajo valor en ROG Ally sin teclado físico. |
| Aviso de grabación en curso con estado/tiempo y control (barra/isla/píldora) | `subshells/orpheus` record drop, `services/Recorder.qml` (`phase`, `elapsedText`, `paused`, `stop()`, `togglePause()`), `modules/bar/RecordingHost.qml` | **PARCIAL** | `Clock.qml` tiene temporizador y pausa/reanudar dentro del reloj; Configs rápidas tiene tile y opciones de grabación; no hay indicador pasivo permanente con acciones. |

### 3.5 Centro de configuración (Hub) y persistencia

| Función/patrón de Ryoku | Evidencia en Ryoku | Estado en Caparazón | Evidencia / nota en Caparazón |
|---|---|---|---|
| Búsqueda global sobre páginas, secciones y filas con palabras clave, sinónimos, plegado de acentos, frase completa priorizada, resultados agrupados con migas, sugerencias cercanas | `hub/quickshell/Hub.qml` (`buildSearchEntries`, `synonyms`, `nearby`), `components/SearchResults.qml`, `schema/*.js` | **NO EXISTE** | `ShellConfigPanel.qml` solo tiene 5 tarjetas (Escala, Apariencia, Música, Barra y dock, Shell); no hay campo de búsqueda ni índice. `NiriConfigsPanel.qml` tiene 4 tarjetas fijas y solo aplica a niri. |
| Catálogo declarativo de filas (secciones, controles toggle/segmented/slider/stepper/picker/text/color/chord/action/handoff/link/path/custom, keywords, defaults, cuándo está disponible) | `schema/*.js` (50 archivos, 974 filas `id`), `hub/quickshell/registry/registry.js` (52 páginas), `components/RowControl.qml` | **PARCIAL / NO EXISTE** | Existen componentes reutilizables (`ConfigCard`, `SettingSwitch`, `SettingSlider`, `SegmentedChoice`, `DropdownChoice`, `StepperInput`, `CompactToggle`, `PositionPicker`, `ScalePicker`, `ToggleRow`), pero sin catálogo/registro ni búsqueda. |
| Aplicar al instante sin Guardar, aviso con Deshacer, «Cambios recientes», reset por página, errores por fila y reintento | `Hub.qml`, `Singletons/Changes.qml`, `docs/ui-ux.md` | **NO EXISTE** | Caparazón aplica al instante en varios controles (escritura atómica con Python/CLI) y muestra mensajes de estado; no hay pila de undo, reset ni historial de cambios. `tests/test_config_panel_design.py` fija las 5 tarjetas actuales. |
| Previsualizaciones vivas por página, galería de estilos, miniaturas, barra/dock preview, tira de especificaciones, outliner, resumen vivo al pasar por el árbol | `hub/quickshell/components/previews/*`, `PageHeader.qml`, `nav/*`, `registry/summaries.js` | **PARCIAL** | Caparazón tiene miniaturas de paletas y vista previa de barra/dock en Apariencia/Barra y dock; no tiene outliner ni resumen vivo. |
| Enlaces profundos y alias (`ryoku-shell hub open <page>/<row>`, `page-alias`) y reset de página | `ShellBody.qml` IPC `nav`, `registry.js` (`aliases`), `Hub.qml` | **NO EXISTE** | IPC de Caparazón solo abre `menu2` con categoría (`calendario`, `configs`, etc.); no permite abrir una tarjeta/fila concreta. Útil para atajos y para acciones del lanzador. |
| Ajustes de notificaciones, sonidos por evento, batería/potencia, quick settings, lanzador, portapapeles, rendimiento, respaldo/importación, sistema | `hub/quickshell/schema/*`, `pages/*` | **PARCIAL / NO EXISTE** | Caparazón solo tiene tarjetas de Escala/Apariencia/Música/Barra y dock/Shell (actualización + sonidos). Faltan las categorías de notificaciones, batería, portapapeles, lanzador, quick settings, rendimiento, sistema/acerca de. |
| Páginas de lockscreen, pantallas, teclado, ratón/táctil, ventanas, atajos, compositor, usuarios, cuentas, teléfono, IA, tienda, actualizaciones con snapshot/rollback | `hub/quickshell/pages/{Displays,Keyboard,MouseTouchpad,WindowStyle,WindowBehaviour,Shortcuts,LockScreen,Users,...}.qml` | **NO APLICA / PARCIAL** | KDE Plasma/SteamOS ya gestionan pantallas, perfil de color, bloqueo, idioma/teclado, atajos globales, efectos/idle/lid; Caparazón tiene actualizador/guardián propios (`UpdateStatus`, `UpdateChip`). No duplicar; solo batería/potencia y notificaciones/shell propias. |
| Patrón de escritura única (`Changes`): settings por bus, store desktop por backend, comandos con lectura asíncrona, validación, errores y undo | `Singletons/Changes.qml`, `SettingsWrites.js`, `backend/*` | **PARCIAL** | Caparazón escribe varios JSON con Python embebido/atómico (`ShellConfigPanel.qml`, `ThemeStyle.qml`, `MusicSettings.qml`, `caparazon-wm`); no hay capa común de validación/errores/undo. |

### 3.6 Widgets de escritorio, Stage, notas

| Función/patrón de Ryoku | Evidencia en Ryoku | Estado en Caparazón | Evidencia / nota en Caparazón |
|---|---|---|---|
| 10 widgets integrados: reloj (12 caras + 3 estilos de fecha), calendario (glass/paper, festivos, eventos locales), música (cover/glass, letras, visualizador, vídeo), all-in-one, stats (CPU/GPU/RAM/red/disco/temp/batería/fan), clima compacto/completo, notas (libreta), Day Progress (anillo/arco), shape, visualizador | `modules/desktop/{clock,calendar,music,aio,stats,weather,notes,dayprogress,shape}/`, `modules/desktop/Desktop.qml`, `modules/desktop/options/*` | **NO EXISTE** (solo visualizador de audio) | Caparazón tiene `modules/music/DesktopVisualizer.qml` (capa Bottom, franja inferior, barras/ondas/sólido) y paneles de música/calendario/clima/monitor dentro del menú; no hay widgets de escritorio. |
| Host de widgets: capa Bottom por monitor, input solo en widgets, placement por zonas o píxel libre, arrastrar/escalar/bloquear, opacidad, fondo none/card/glass, radio/padding/borde, color/gradiente, opciones por widget, menú contextual | `modules/desktop/Desktop.qml`, `WidgetSlot.qml`, `WidgetInspector.qml`, `WidgetMenu.qml`, `Singletons/Config.qml` (~685 líneas, claves por widget por monitor) | **NO EXISTE** | No hay host de widgets ni store `widgets.json`. `DesktopVisualizer` demuestra que `PanelWindow` en `WlrLayer.Bottom` funciona en KDE/KWin; su máscara es 0×0 (no recibe input). |
| Editor de escritorio (Stage): arrastrar, marquesina, multiselección, alinear, snap, undo/redo, escalar/guardar, X-ray de capas, detrás/delante del recorte del wallpaper, inspector embebido | `modules/stage/*`, `stage/modules/ii/editMode/*`, `docs/stage.md` | **NO EXISTE / NO APLICA en parte** | Un editor táctil de widgets (mover/escalar/bloquear/ajustar/undo) sí aporta; la composición con recortes del wallpaper, X-ray y capas detrás/delante **NO APLICA** porque el wallpaper es de KDE. |
| Iconos de escritorio, carpetas, stacks, arrastrar apps, menú contextual sobre wallpaper | `docs/stage.md` (Desktop icons), `modules/desktop/DesktopContextMenu.qml`, `stage/modules/ii/background/shortcuts/*` | **NO APLICA** | KDE Plasma ya tiene escritorio, iconos, carpetas y menú contextual propio. Caparazón no debe interceptar el clic derecho sobre el wallpaper vacío (sí el de sus widgets). |
| Stage wallpaper: Plain/Depth/Parallax/Spatial, recortes, modelos rembg/Depth Anything, X-ray, parallax por ratón/música, wallpaper por workspace | `docs/stage.md`, `modules/stage/*`, `scripts/ryostage` | **NO APLICA** | Fondo y efectos son de KDE; modelos ML pesados (4.6 MB–1.3 GB) y dependencia Python/ONNX no encajan en SteamOS ni en el objetivo de bajo consumo. |
| Visualizador de escritorio: múltiples instancias, ~20 estilos, color/gradiente, formas, rotación, reflejo, bloom, ganancia, sensibilidad, colocación libre, reacción a música | `modules/visualizer/*`, `modules/desktop/options/VisualizerOptions.qml`, `services/Visualizer.qml` | **PARCIAL** | Caparazón tiene 3 formas (barras/ondas/sólido) en el cuarto inferior del monitor principal, sin instancias múltiples ni color/colocación/ganancia configurables; integrado con `Spectrum.qml`/`SpectrumMath.js`. Se puede ampliar ligeramente sin portar Stage. |
| Notas: modelo de bloques (`text/heading/list/code/quote/callout/divider/image/ink/table/linkPreview/fileLink/audio/embed`), índice + un archivo por nota, Markdown bidireccional, plantillas, búsqueda con operadores/backlinks, revisiones/diff, previews de enlaces, importación Google Keep, exportación MD/HTML/ZIP/PDF, sync Google Drive | `stage/services/NotesService.qml`, `stage/services/notes/NotesDocument.js`, `NotesMarkdown.js`, `NotesSearchIndex.js`, `NotesRevisions.qml`, `NotesStore.qml`, `stage/scripts/notes/{notes_store,notes_export,keep_import,link_preview}.py` | **NO EXISTE** | No hay notas en Caparazón. En el checkout revisado están el modelo/servicios/scripts; no se localizó una app QML completa de notas, solo el widget de libreta plana `desktop/notes/NotesWidget.qml` (escribe `~/.local/state/ryoku/desktop-notes.txt` con debounce 400 ms). Para Caparazón se propone un subconjunto ligero (Top 5), no el editor de bloques/ink/cloud. |
| Widgets de terceros/contributed sets y plugins de escritorio (manifiesto, opciones, placement, loaders) | `modules/desktop/ContributedWidgets.js`, `PluginDesktopSlot.qml`, `services/Shells.qml`, `docs/plugins.md` | **NO EXISTE / NO APLICA ahora** | Requiere un sistema de plugins/Store con validación de seguridad; alto esfuerzo y riesgo. Posponer; si se hace, empezar por widgets declarativos locales, no QML arbitrario con shell. |

### 3.7 Captura, grabación, OCR, selector de color, portapapeles

| Función/patrón de Ryoku | Evidencia en Ryoku | Estado en Caparazón | Evidencia / nota en Caparazón |
|---|---|---|---|
| `ryoshot`: barra flotante (Shot, Beautify, OCR, Search, Record), objetivo región/ventana/pantalla, retardo 0/1/3/5/10 s, guardar/portapapeles/ambos, anotación (lápiz/formas/texto/desenfoque/pixelado), deshacer/rehacer, pin, subir, enviar al teléfono, hoja de atajos, ajustes (carpeta, blur, zoom, copiar al guardar) | `ryoku/shell/quickshell/ryoshot/*`, `docs/sidebars.md`, `ryoku/shell/scripts/ryoku-cmd-ryoshot` | **PARCIAL** | Caparazón tiene `caparazon-wm screenshot [full\|window\|region]` con Spectacle (y niri), retardo y modos en `Clock.qml`, grabación con opciones + pausa/reanudar; sin anotaciones, editor, retardo desde Configs, atajos configurables ni acciones post-captura. |
| Beautify: tarjeta con fondo (sólido/degradado/imagen), padding, esquinas, borde, sombra, brillo/contraste/saturación, proporción, marca de agua, looks predefinidos, exportar | `ryoshot/beautify/Studio.qml`, `beautify/parts/Looks.qml`, `lib/beautify.js` | **NO EXISTE** | Alto esfuerzo y poco crítico para ROG Ally; posponer (o versión mínima de copiar con padding si el tiempo lo permite). |
| OCR de región con `tesseract` + copiar a portapapeles + notificación; enlaces de modelos de idioma en directorio privado; detección de idioma por locale | `ryoku/shell/scripts/ryoku-cmd-ocr`, `docs/sidebars.md` | **NO EXISTE** | `tesseract` está en el host (`/usr/bin/tesseract`) pero **solo tiene `afr` y `osd`**; faltan `eng`/`spa` en `/usr/share/tessdata`. Se pueden descargar traineddata a `~/.local/share/caparazon/tessdata` sin root (Ryoku usa ese patrón de directorio privado). |
| QR/códigos de barras (`zbarimg`, region/window, copiar y abrir URL) | `ryoku/shell/scripts/ryoku-cmd-qr-scan`, `providers/actions/catalog.js` | **NO EXISTE** | `zbarimg` **no está** en el host; dependencia extra no garantizada. Posponer/opcional. |
| Selector de color: en Hyprland `hyprpicker`; en `ryoshot` lupa/pixel sobre captura congelada y eyedropper; notificaciones con copiar HEX/RGB/HSV | `ryoku/shell/scripts/ryoku-cmd-color-picker`, `ryoshot/Overlay.qml`, `ColorPopover.qml`, `providers/actions/catalog.js` | **NO EXISTE** | `hyprpicker`/`grim`/`slurp` no están en el host y el enfoque `wlr-screencopy` no aplica a KWin. Alternativa: Spectacle a PNG temporal + overlay QML con lupa; decidir lector de píxel (QML/Python) y probar. |
| Grabación de pantalla con GPU Screen Recorder, pausa/reanudación, audio escritorio/mic, overlay de pulsaciones y cámara, notificación de guardado con Open/Show in folder/Copy path | `services/Recorder.qml`, `modules/capture/*`, `ryoku/shell/scripts/ryoku-cmd-recording-saved`, `ryoku/shell/scripts/ryoku-cmd-record` | **PARCIAL** | Caparazón ya integra GSR/Spectacle, opciones resolución/FPS/cursor/códec/audio, pausa/reanudación, estado y grabación (`QuickSettingsPanel.qml`, `Clock.qml`, `caparazon-wm.py`). Faltan notificación global con acciones, indicador pasivo, overlay de teclas (poco útil en Ally), cámara (Ally no tiene webcam → **NO APLICA**), compresión Discord (opcional). |
| `ryopin`: capturas fijadas sobre el escritorio (mover, escalar, desvanecer, borrar) | `ryoku/shell/quickshell/ryopin/*`, `ryoku/shell/scripts/ryoku-cmd-pin` | **NO EXISTE** | Bajo valor para handheld; posponer. |
| Portapapeles: historial persistente de 100 entradas, hasta 10 MiB, imágenes con miniatura y tamaño, binarios con MIME, texto con preview 200 chars, enlaces/colores/comandos/código/archivos detectados, búsqueda por palabras (con texto en imágenes), favoritos (star) que sobreviven a limpiar, borrar con undo 5 s, limpiar todo, poda semanal, paleta Super+V con preview, copiar texto de imagen | `modules/clipboard/{ClipPalette,ClipRow,ClipDetail,ClipTabs,lib/clip.js}.qml`, `services/Clipboard.qml`, `docs/sidebars.md`, `hub/schema/clipboard.js` | **PARCIAL** | Caparazón: `clipboard-watch.py` guarda solo texto (40, 100 000 chars) en JSON; descarta binarios/`\0`; `ClipboardHistoryService.qml`; `AppMenu.qml` pestaña Portapapeles con búsqueda, dedupe, limpiar todo, copiar; miniatura si el texto es ruta `.png/.jpg/.jpeg/.webp` (`tests/test_clipboard_preview_image.py`). Faltan imágenes/archivos como contenido, fijar/alias, borrar individual, undo, vista previa, OCR y más de 40. El watcher actual con `wl-paste --watch` no captura imágenes. |

### 3.8 Música, clima, calendario, monitor del sistema

| Función/patrón de Ryoku | Evidencia en Ryoku | Estado en Caparazón | Evidencia / nota en Caparazón |
|---|---|---|---|
| MPRIS: selección de reproductor (playing > pausado > controlable), controles, seek, loop/shuffle, volumen, carátula, letras sincronizadas (LRCLIB + tiempos por palabra), Canvas/Spotify vídeo, visualizador | `services/{Media,Music,AudioBars,Equalizer}.qml`, `subshells/orpheus/qml/cards/MediaCard.qml`, `desktop/music/*`, `components/LyricsSheet.qml`, `docs/sidebars.md` | **YA EXISTE** (equivalente/superior en varias partes) | Caparazón: `MusicPanel.qml` (reproductor, portada, controles, posición), `LyricsService.qml` + `scripts/lyrics/lyrics.py` (LRCLIB + lrcmux por palabra, caché), compacto vinilo/cassette, `Spectrum.qml`, `MareaVisualizer.qml`, `DesktopVisualizer.qml`. Ryoku añade Canvas/vídeo de fondo por canción, ecualizador 10 bandas, radio y «reconocer canción» (`songrec`); no priorizar vídeo/radio. |
| Ecualizador de 10 bandas PipeWire (filtro inteligente WirePlumber, 8 presets, ±12 dB, bandas en vivo, estado `~/.config/ryoku/equalizer.json`) | `services/Equalizer.qml`, `ryoku/shell/scripts/ryoku-eq`, `docs/bar.md` | **NO EXISTE** | Host tiene `pw-cli`, `pw-dump`, `pactl`, `jq`; es factible sin root con filtro `libpipewire-module-filter-chain`/WirePlumber smart filter, pero es medio-alto esfuerzo y riesgo de audio; posponer como opción avanzada. `easyeffects` está como Flatpak (`com.github.wwmm.easyeffects`). |
| Clima: actual + horaria + 7 días + luna + calidad del aire + viento/dirección + sensación + humedad + ciudad/ubicación override + unidad + reintento/errores | `services/Weather.qml`, `subshells/orpheus/qml/cards/WeatherCard.qml`, `desktop/weather/WeatherWidget.qml`, `hub/schema/time-language.js` | **PARCIAL** | Caparazón: `WeatherService.qml` + `weather.sh` (Open-Meteo actual + 7 días, geolocalización ipinfo, caché 15 min) y lo pinta en `CalendarPanel.qml`; no tiene ciudad configurable, viento, humedad, sensación térmica, horaria, luna, aire ni reintento visible. |
| Calendario: mes con clima por día, festivos por región, eventos locales añadir/eliminar con hora, eventos de Google iCal (externos, solo lectura, recurrencias, caché, colores) | `desktop/calendar/CalendarWidget.qml`, `subshells/orpheus/qml/cards/TodayCard.qml`, `services/{Events,Holidays}.qml`, `subshells/kairos/qml/quicksettings/QuickSettingsPane.qml` | **PARCIAL** | Caparazón tiene `CalendarPanel.qml` + `CalendarService.qml` + `gcal.py` con calendarios Google iCal de solo lectura, recurrencias, caché, colores, múltiples calendarios (`tests/test_calendar_google.py`) y clima en cada día. **Falta añadir/eliminar eventos locales** (no hay escritura) y **festivos**. La parte externa es superior; añadir eventos locales ligeros es bajo-medio esfuerzo. |
| Monitor del sistema: muestreo nativo 4 Hz solo mientras visible, gráficas CPU/RAM/GPU/red/disco/temperaturas, por núcleo, frecuencia, VRAM/potencia GPU, disco, fan RPM, batería; hover con detalle | `sidebar/ControlsHero.qml`, `Vital*.qml`, `services/{Sysinfo,StatsFeed}.qml`, `plugin/systemmonitor.cpp`, `docs/sidebars.md` | **PARCIAL** | Caparazón: `ResourceMonitorService.qml` + `resource-monitor.sh` bash 1 Hz (CPU, RAM, GPU AMD `gpu_busy_percent`, swap, red, temperatura, perfil), historial 120, `SystemMonitorPanel.qml` (pestañas, gráfica, modelo CPU), anillos ocultables, `tests/test_resource_monitor_output.py`. Faltan disco, por núcleo, frecuencia, VRAM/potencia GPU, fan RPM; el sondeo corre siempre (no pausa al ocultar/dormir). No hace falta C++/Go: se puede ampliar Python/script y pausar. |
| Tiempo de uso por app (`ScreenTime`), tiempo de sesión (`Session`), hora global 24 h compartida | `services/ScreenTime.qml`, `services/Session.qml`, `Sky`/`TimeFormat` | **PARCIAL** | Caparazón tiene `SessionService.qml` + `session.sh` (uptime de sesión/sistema); no tiene ScreenTime (opcional, bajo valor) ni preferencia global 12/24 h (Caparazón usa 12 h fija en reloj y algunos paneles; no es prioritario para español). |

### 3.9 Red, Bluetooth, audio, energía/batería, rendimiento, suspensión

| Función/patrón de Ryoku | Evidencia en Ryoku | Estado en Caparazón | Evidencia / nota en Caparazón |
|---|---|---|---|
| WiFi: radio, escaneo, redes guardadas/seguras, conectar con contraseña, red oculta, olvidar, bandas 2.4/5 GHz, portal cautivo «iniciar sesión» | `sidebar/cards/SystemWifiPage.qml`, `kairos/qml/quicksettings/pages/WifiPage.qml`, `services/Network.qml` (daemon) | **PARCIAL (árbol de trabajo)** | Base: `QuickSettingsPanel.qml` alternaba radio y `WifiNetworkMenu.qml` listaba redes con `connect()/disconnect()`. En cambios concurrentes: `connectWithPsk(psk)` con campo `TextInput` modo contraseña y `forget()` con confirmación (tests `test_quick_settings_ambxst.py`); no se registra la contraseña. Faltan red oculta, portal cautivo, bandas, estados de error más finos; en host hay `nmcli`. |
| Bluetooth: radio, escaneo, emparejar/conectar/desconectar, confianza/desconfianza, olvidar, batería, icono por tipo, estado de error | `sidebar/cards/SystemBluetoothPage.qml`, `kairos/.../BluetoothPage.qml`, `services/BluetoothPower.qml`, `BtLink.qml` | **PARCIAL (árbol de trabajo)** | Base: escanear/conectar/desconectar/batería. En cambios concurrentes: `BluetoothDeviceMenu.qml` añade olvidar (doble confirmación) y emparejar (`BluetoothDevice.pair`) con estado «Emparejado/Sin emparejar»; falta confiar/desconfiar y errores de emparejamiento detallados. `bluetoothctl` está en el host como fallback. |
| Mezclador de audio: salida/entrada por dispositivo, volumen por app (streams PipeWire), mute por app, icono/nombre de app, selección de dispositivo por defecto, códec/perfil Bluetooth | `services/Audio.qml`, `sidebar/MixerDrawer.qml`, `MixerRow.qml`, `kairos/.../SoundPage.qml`, `controls/AudioMixerPanel.qml` | **PARCIAL (árbol de trabajo)** | Base: solo sinks/sources. En cambios concurrentes: `AudioDeviceMenu.qml` lista streams de salida/entrada de PipeWire con slider, mute y % (clave `isStream`/`audio`); falta códec/perfil Bluetooth y selección de stream por app más allá de esta lista. `Pipewire.nodes` de Quickshell está disponible. |
| Volumen: paso configurable 1–20 % (`audio.volumeStep`), boost hasta 150 %, protección auditiva «ear-bang» (limita saltos >15 %) | `schema/sounds.js`, `services/Audio.qml`, `subshells/orpheus/qml/modules/Controls.qml` | **PARCIAL (árbol de trabajo)** | Caparazón ya tiene boost 100–150 % en `QuickSlider.qml`; en cambios concurrentes se añadió `Protección auditiva` (limita saltos >0,15 en sink y streams, persistida en `quick-settings.json`, toggle `CompactToggle`). Faltan paso de volumen configurable y aviso/indicador al limitar; revisar que el arrastre continuo no genere saltos artificiales. |
| Brillo: por monitor (backlight interno o DDC/CI externo), sincronizado, nivel exacto; vibrance (nvibrant, persistente) | `services/Devices.qml`, `sidebar/ControlsLevels.qml`, `BrightnessDrawer.qml`, `kairos/.../DisplayPage.qml` | **PARCIAL** | Caparazón: `caparazon-wm brightness` lee/escribe el primer backlight interno o primer monitor DDC (`brightness_state`/`brightness_apply`), sin selector ni `--output`; `QuickSettingsPanel.qml` muestra un único slider de brillo. `ddcutil` está en el host. Vibrance no aplica (no hay `nvibrant`). |
| Luz nocturna: apagada/suave/media/fuerte, temperatura configurable, programación, estado reactivo | `services/Nightlight.qml`, `schema/power.js`/`displays.js`, `caparazon-wm nightlight` (KDE KWin o wlsunset) | **YA EXISTE / PARCIAL** | Caparazón: tile que cicla `off/soft/medium/strong` vía `caparazon-wm nightlight` (KWin en Plasma), con modo KDE que guarda/restaura la configuración previa. Ryoku añade programación/horario y temperatura libre; KDE ya tiene programación en su configuración; no duplicar. |
| Batería: anillo + %; estado y tiempo restante/lleno en tooltip; resumen de carga/tiempo en Configs rápidas; salud/energía/tasa | `services/Battery.qml`, `PopoutBatteryGauge.qml`, `docs/power.md` | **YA EXISTE** | Caparazón: `modules/bar/BatteryIndicator.qml` (anillo, icono, color, tooltip con estado y `timeToEmpty`/`timeToFull`), `QuickSettingsPanel.qml` (`batterySummaryText`), `tests/test_battery_indicator.py`. |
| Avisos de batería: umbral de aviso configurable 5–50 % (defecto 25) y crítico 1–49 % (defecto 10), activar/desactivar cada uno, test, `notify-send` urgencia crítica/normal, respeta DND pero crítico atraviesa (configurable), no repetir hasta reconectar cargador | `services/BatteryAlerts.qml`, `BatteryAlertPolicy.js`, `hub/schema/power.js`, `docs/power.md` | **PARCIAL** | Caparazón: `BatteryAlertService.qml` con umbrales fijos 20/10, `notify-send`/`gdbus` sin acciones, se rearma al enchufar; sonido vía `NotificationServer` (DND suprime sonido). Falta todo lo configurable/test/acciones/críticas atraviesan DND. |
| Perfil energético: ahorro/equilibrado/rendimiento, chip en barra y Configs rápidas, backend SteamOS/Plasma/ppd | `services/PowerProfiles.qml`, `subshells/orpheus/qml/cards/PowerCard.qml`, `docs/power.md` | **YA EXISTE (mejor adaptado)** | Caparazón: `PowerProfile.qml`, `ProfileService.qml` + `profile.sh` (steamosctl/Solid/ppd), `caparazon-wm power-profile`, chip en barra y tile en Configs rápidas. |
| Ahorro automático/efectos de ahorro: cambiar a ahorro en batería, teclado retroiluminado al mínimo, panel a 60 Hz, atenuar pantalla al 60 %, restaurar al volver AC | `services/Perf.qml`, `services/lib/effects.js`, `schema/power.js`, `ryoku-power` | **NO EXISTE / NO APLICA en parte** | Caparazón no tiene estos automatismos. En SteamOS/ROG Ally habría que validar `steamosctl`/KDE/kscreen y permisos; no asumir root. Posponer o hacer solo «perfil + pausa de efectos de la shell» (Top 9). |
| Ajuste de CPU por perfil (governor, EPP, maxFreqPct, platform_profile), límite de carga, ASPM, información MUX/GPU | `schema/power.js`, `docs/power.md`, `ryoku-power`, `ryoku-gpu-mux` | **NO EXISTE / NO APLICA inicialmente** | Requiere hardware/sysfs con permisos y validación por modelo (Ally no es el G14 de referencia); KDE/SteamOS ya ofrecen perfiles. No portar sin pruebas de hardware; sería un modo avanzado futuro. |
| Política de tapa, tiempos de inactividad, botón de encendido | `services/LidPolicy.qml`, `schema/power.js`, `ryoku-idle` | **NO APLICA** | KDE Plasma/SteamOS/login1 gestionan inactividad, tapa y botón; duplicarlo choca. |
| Modo juego: flag persistente, activa DND (guarda y restaura), perfil `performance`, pausa wallpaper, apaga WiFi powersave/wake-on-LAN y ajustes de sistema (AC only en Ryoku), reduce efectos de la shell | `services/Flags.qml`, `scripts/ryoku-cmd-game-mode`, `services/Perf.qml`, `docs/performance.md` | **NO EXISTE** | Caparazón no tiene modo juego; solo perfil energético manual y tile «Modo Marea» (visual). Ryoku exige AC; para ROG Ally conviene permitir en batería con aviso o al menos no impedir el toggle. |
| Rendimiento de la shell: `Perf` con niveles (lowPower, perfil Power Saver, batería, Game Mode, presencia oscura, reduce motion), `pollFactor`, `msaa`, congelar/descargar visualizador/analizadores, motion ambiental desactivado en silencio | `services/Perf.qml`, `services/Presence.qml`, `services/Motion.qml`, `services/Sysinfo.qml`, `docs/performance.md` | **NO EXISTE** | Caparazón: `ResourceMonitorService` muestrea siempre 1/s; `DesktopVisualizer` se apaga solo por toggle; `Spectrum`/`Marea` corren con reproducción; no hay pausa al bloquear/apagar pantalla ni modo de bajo consumo de la shell. |
| Presencia oscura (sesión bloqueada o pantallas apagadas) para pausar samplers y analizadores | `services/Presence.qml`, `docs/performance.md` | **NO EXISTE** | No hay hook en Caparazón; los procesos de sondeo siguen tras bloquear/apagar pantalla. Se puede detectar con logind/DBus o `qdbus6`/`gdbus` (host los tiene). |
| Suspensión/reanudación: `PrepareForSleep`/`Session.Lock`, `SuspendManager`, `wakeReady` 3 s, pausar/reanudar servicios, `ryoku-shell suspend` falla-cerrado con bloqueo | `backend/pkg/svc/sleep`, `services/SuspendManager.qml`, `services/SessionActions.qml`, `docs/power.md` | **NO EXISTE** | Caparazón no tiene hook de suspensión; `PowerMenu.qml` ofrece bloquear/cerrar sesión/apagar/reiniciar (con despedida), **no Suspender**. `gdbus`, `dbus-monitor`, `loginctl` presentes. |
| Acciones de sesión con hold-to-activate o doble pulsación (lock/sleep directos; logout/restart/shutdown con confirmación); apagado seguro | `sidebar/HoldButton.qml`, `Cards/ControlsBar.qml`, `kairos/.../PowerPage.qml`, `services/SessionActions.qml` | **PARCIAL / NO APLICA** | Caparazón usa clic + despedida japonesa animada (`PowerMenu.qml`) como confirmación; no cambiar ese rasgo por hold salvo que se quiera opción. Sí añadir «Suspender». |
| Sonidos del sistema: cargador conectado/desconectado, batería muy baja (cada minuto <4 %), batería llena, USB añadido/quitado, obturador de captura, cambio de volumen | `schema/sounds.js`, `services/BatteryAlerts`/`Flags`/`Capture` (llaman a sonidos por bus) | **PARCIAL** | Caparazón: `sound.json` + `playsound.sh` (tema KDE) + `NotificationSoundSettings.qml`; reproduce sonidos de notificación, volumen, éxito/error de actualización. Faltan eventos de cargador/batería llena/USB/obturador y toggles por evento. |

### 3.10 Temas, wallpaper, bloqueo, atajos, plugins/Store, teléfono/dictado/IA

| Función/patrón de Ryoku | Evidencia en Ryoku | Estado en Caparazón | Evidencia / nota en Caparazón |
|---|---|---|---|
| 4 lenguajes de diseño (Lithic/Material/Adwaita/Fluent), 3 fuentes de color (propio/wallpaper/fijo), 57 paletas, contraste/tinte, modo claro/oscuro/auto/sol, plantillas matugen para GTK/KDE/qt6ct/terminales/apps | `docs/ui-ux.md`, `docs/theming.md`, `hub/pages/Style.qml`, `ryoku/shell/matugen/*`, `ryoku/ui/*` | **NO APLICA** como diseño / **YA EXISTE** equivalente | Caparazón tiene 5 paletas propias (`ThemeStyle.qml`, `MatugenPalette.qml`), modo automático por hora, `accent-theme`/matugen, sincronía KDE/GTK y app-theme (`caparazon-wm app-theme`, `kde-theme-sync`). Mantener MambaNegra/Nothing; no importar Lithic ni 57 temas. |
| Looks guardados / presets de estilo / rices | `stage/modules/ii/editMode/EditStylePresets.qml` (`style-presets.json`), `docs/ryogami.md` (rices), `docs/store.md` | **NO EXISTE** | Caparazón no guarda presets de configuración; los 5 estilos son paletas, no escenas completas. Se propone «escenas» (Top 8). |
| Wallpaper: biblioteca, búsqueda/descarga (Wallhaven, Unsplash, Workshop…), video/Web, transiciones (75 efectos), paleta desde wallpaper, ajuste por monitor/workspace, optimización WebP | `docs/ryogami.md`, `modules/wallpaper/*`, `ryogami` | **NO APLICA** | KDE gestiona fondo; Caparazón ya deriva acento de KDE/matugen. No duplicar biblioteca, downloader, videos ni transiciones. |
| Lockscreen `qylock` + SDDM, PAM, huella, llave de seguridad, face unlock, skins | `ryoku/lockscreen/*`, `docs/ryoku.md` | **NO APLICA** | KDE Plasma/SteamOS tienen bloqueo/PAM/greeter; no tocar PAM ni reemplazar SDDM. |
| Overview/workspaces/expo, layouts (dwindle/master/scrolling), reglas de ventana, atajos del compositor, plugins de Hyprland, Hyprdrive | `modules/overview/*`, `hub/schema/{window-behaviour,shortcuts,window-manager,app-rules}.js`, `docs/subshells.md` | **NO APLICA** | KWin/Plasma y niri configs (alpha) ya cubren su parte. Caparazón tiene `NiriConfigsPanel` solo para niri; no portar a KDE. |
| Selector/editor de atajos de teclado, hoja de atajos, comandos | `hub/pages/Shortcuts.qml`, `modules/kit/sections/keys/*`, `components/CheatsheetHost.qml` | **NO APLICA / NO PRIORITARIO** | KDE Plasma es dueño de los atajos globales; Caparazón instala Meta. Una hoja de atajos de Caparazón sería opcional. |
| Plugins de shell (`Ryoku.PluginKit`; manifiestos; hosts desktopWidget/framePopout/topbarGlyph/sidebarCard; validador; sin sudo; red declarada; estado en `$XDG_STATE_HOME`), add-ons y extensiones | `docs/plugins.md`, `plugins/kit/*`, `sidebar/SidebarPlugins.qml`, `sidebar/ExtensionsBoard.qml` | **NO EXISTE / NO PRIORITARIO** | Alto esfuerzo y superficie de seguridad; posponer. Si se hace en el futuro, empezar por widgets de datos declarativos, no QML arbitrario con acceso a shell. |
| RyoStore: catálogo firmado, subshells, docks, launchers, temas, rices, iconos, perfiles; transacciones, receipts, rollback | `docs/store.md`, `apps/ryostore/backend/*`, `docs/subshells.md` | **NO APLICA** | SteamOS inmutable y Caparazón no necesita tienda ni perfiles de cuenta; el actualizador/guardián propio ya cubre mantenimiento. |
| Actualizaciones con canal, snapshot/rollback, doctor, recovery, vault para agentes, cuenta Ryoku/badges/Card Studio | `docs/updates.md`, `docs/ryoku.md`, `docs/vault.md`, `hub/pages/{Updates,RyokuAccount}.qml` | **PARCIAL / NO APLICA** | Caparazón ya tiene `UpdateStatus`, `UpdateChip`, `caparazon-update*`, `caparazon-guardian.sh`; no portar cuenta/badges/vault/doctor/snapshots. |
| Teléfono: KDE Connect (dispositivos, notificaciones espejo, contactos, alarmas, llamadas), scrcpy (espejo, cámara, micrófono, teclado), envío de capturas | `modules/phone/*`, `services/Dictation.qml`? (no), `docs/sidebars.md` (Kit Phone), `hub/schema/phone.js` | **NO EXISTE / NO PRIORITARIO** | `kdeconnect-cli` está en el host; KDE Connect ya puede usarse como app. Integración profunda (scrcpy, espejo, cámara) es alto esfuerzo y poco alineada con ROG Ally. |
| Dictado/escritura por voz local (Parakeet/transcribe.cpp, wake word, comandos de voz, comprobación de micrófono, modelos, tarjeta bajo el campo) | `docs/dictation.md`, `modules/dictation/*`, `services/Dictation.qml`, `ryoku/shell/scripts/ryoku-dictate`? | **NO EXISTE / NO PRIORITARIO** | Alto esfuerzo, modelos de cientos de MB y dependencia de micrófono/teclado virtual; no es prioridad del shell. |
| IA/Ask (Alt+Space búsqueda web, sugerencias, definición, Wikipedia, multi-motor, caché/salud), Kit (descargas, comandos, devtools offline, test de mecanografía, bots), Ryoni/agentes | `modules/ask/*`, `modules/kit/*`, `docs/sidebars.md`, `docs/ryoku.md` | **NO EXISTE / NO APLICA (IA)** | La búsqueda web simple sí puede entrar al lanzador (Top 6). El resto (descargas multihilo/Go, bots, agentes, IA) es alto esfuerzo y no encaja con el objetivo; opcional futuro añadir 2–3 utilidades offline (JSON/Base64/UUID) si se desea. |
| Pantalla de bienvenida (Hello/Subshell/Wallpaper/Style/Keys/Ready) con presets de primer arranque | `ryoku/shell/quickshell/welcome/*` | **NO EXISTE (opcional)** | No prioritario; Caparazón ya tiene instalador y README. La idea de ofrecer 2–3 escenas tras instalar encaja con Top 8. |

---

## 4. Top 10 a integrar en Caparazón-shell

Cada propuesta es **reimplementación propia** con el estilo Caparazón
(MambaNegra/Nothing, `Theme.qml`, sin `QtQuick.Controls`, sin transparencias
nuevas) y sin tocar configuración de KDE/KWin/SteamOS.

### Top 1 — Centro de notificaciones completo (toasts overlay, acciones, historial, agrupación, DND persistente)

**Por qué:** es el mayor hueco funcional y lo confirman tanto Ambxst como
Ryoku. En el commit base una notificación solo se ve si la barra se revela; no
hay acciones (`responder`, `abrir`, `archivar`), no hay historial tras recargar
ni DND persistente. En el árbol de trabajo ya se inició la persistencia
(`modules/notifications/state_store.py`, historial de 50 en
`notifications.json`, `quick.json` para DND/Despierto), `actionsSupported: true`
y botones de acción para la notificación viva en `NotificationHistory.qml`;
**falta** el overlay/toast independiente, la agrupación por app, las acciones
en el toast y la acción `default`, la pausa/despiece táctil, las copias de
notificaciones cerradas por el emisor, el bypass de críticas configurable, las
imágenes en historial, el botón de prueba y migrar los avisos internos de
batería/captura/OCR a esta API. Ryoku aporta reglas concretas que Ambxst no
detalla:
- TTL: crítico o `expire_timeout=0` persiste; `-1` usa duración global;
  `>0` usa `min(global, valor)`.
- Dedupe por id **y por contenido** (`appName+summary+body`), reubicando al
  frente con temporizador nuevo.
- `keepsClosed`: si la app emisora cierra su propia notificación (navegador/chat),
  se guarda una copia en el historial; los transitorios, `resident`, hints
  `value` y notificaciones de KDE Connect no.
- `critical_bypass_dnd` configurable (por defecto sí); Game Mode retiene
  también las críticas.
- Tarjeta compacta (2 líneas) que se expande; acciones siempre visibles;
  acción `default` como botón de abrir; imagen adjunta o icono de app con
  fallback; contador `+N` en el toast; columna overlay pasiva.

**Diseño para Caparazón:**
1. **Modelo central** (`modules/notifications/NotificationCenter.qml` o en
   `shell.qml`): reutilizar/extender el `state_store.py` existente y el modelo
   de `shell.qml`; mantener `trackedNotifications` vivas, `popups` (con TTL y
   pausa/reanudación), `inbox` (con copias de cerradas), dedupe por id y
   contenido, límite 100, `dnd` y `hasUnread`. Guarda historial en JSON
   (máx. 100; campos appName, summary, body, appIcon, image, desktopEntry,
   urgency, stamp; `actions` solo para notificaciones vivas) y DND/estado en
   `quick.json`/`quickstate.json` (ver Top 9). Toda escritura vía
   `caparazon-wm`/script Python, lectura con `FileView`. No descartar las
   notificaciones anteriores en `onNotification` salvo que se supere el límite
   del historial.
2. **Acciones:** ya está `actionsSupported: true` en el árbol; conservar la
   instancia viva mientras esté en toast/historial; leer `notification.actions`,
   separar `identifier === "default"` (botón «abrir») y botones con `text`; al
   pulsar, invocar y cerrar. Para notificaciones internas (batería, captura,
   grabación, OCR) exponer una API local con handlers (`open`, `folder`,
   `copy`, `savings`, `ignore`) sin pasar por `notify-send`; esto permite
   reutilizar los botones tanto en toast como en historial.
3. **Toast overlay** (`modules/notifications/ToastWindow.qml`,
   `ToastCard.qml`): `PanelWindow` con `WlrLayershell.layer: WlrLayer.Overlay`,
   `exclusionMode: Ignore` (o `exclusiveZone: -2` como en `PowerMenu.qml`),
   sin foco de teclado, `mask: Region` limitada a las tarjetas; pantalla
   activa/principal de `ShellLayout`, margen respecto a barra/dock; ancho
   objetivo 340–360 px; tarjeta `Theme.surface`/`Theme.chip` opaca,
   `radius: Theme.radius`, borde `Theme.m3OutlineVariant`, sombra `MultiEffect`
   como las burbujas existentes; sin transparencias nuevas. Mostrar hasta 3–4
   toasts apilados o un toast con «+N más»; clic expande, botón cerrar 44 px,
   deslizar arriba/abajo para descartar, pulsación larga pausa el temporizador
   (sustituye al hover en táctil). No tapar el área de la barra si está visible;
   si está auto-oculta no hace falta revelarla (el toast ya es visible).
4. **Historial** (`NotificationHistory.qml`): agrupar por app con icono,
   contador y «Ver más»; mostrar urgencia crítica (borde/etiqueta `m3Error`, no
   rayas decorativas), imagen si está activada, acciones disponibles mientras
   esté viva, abrir app (`desktopEntry` vía `openapp.sh`), DND, limpiar todo
   con confirmación. Chip de barra `NotificationChip.qml` sigue existiendo pero
   consume el mismo modelo y sin `dismiss()` de todas las anteriores.
5. **Ajustes** (en Configs, Top 2): «Mostrar imágenes» (off por defecto),
   «Alertas críticas atraviesan No molestar» (on por defecto), «Duración»
   (5 s), «Enviar notificación de prueba»; toggles de sonido por evento en
   Sounds (opcional). Mantener `sound.json` y `scripts/playsound.sh` actuales;
   añadir cues opcionales `charger`/`battery-full` si se desea.

**Archivos Caparazón a tocar:** `shell.qml`, nuevo `modules/notifications/{NotificationCenter,ToastWindow,ToastCard,notification_utils.js}`,
`modules/bar/NotificationChip.qml`, `modules/bar/Bar.qml` (si se mantiene chip),
`modules/secondmenu/NotificationHistory.qml`, `modules/secondmenu/CalendarPanel.qml`,
`modules/secondmenu/QuickSettingsPanel.qml`, `modules/secondmenu/ShellConfigPanel.qml`,
`modules/bar/BatteryAlertService.qml`, `modules/bar/Clock.qml`,
`integration/bin/caparazon-wm.py` (subcomando `notification-history`/`state`),
tests `tests/test_notification_*.py`, `tests/test_second_menu_wiring.py`
(actualizar contrato de «sin toast overlay» de forma intencional).

**Dependencias:** ninguna nueva (Quickshell Notifications, `FileView`,
Python). Sin root. **Esfuerzo:** medio. **Riesgo:** conservar la instancia viva
para acciones; no robar foco; no duplicar toasts al recargar; multi-monitor.

### Top 2 — Centro de Configs con búsqueda, categorías y cambios con Deshacer

**Por qué:** Caparazón solo tiene 5 tarjetas en `ShellConfigPanel.qml` y no hay
buscador; Ryoku demuestra que un catálogo declarativo de filas + búsqueda con
sinónimos/acentos + salto a la fila + undo es lo que convierte una shell en algo
configurable sin editar archivos. En Caparazón ya existen los componentes visuales
(`ConfigCard`, `SettingSwitch`, `SettingSlider`, `SegmentedChoice`,
`DropdownChoice`, `StepperInput`, `CompactToggle`, `PositionPicker`,
`ScalePicker`, `ToggleRow`) y el `SecondMenu` con rail; solo falta el catálogo,
la búsqueda y la capa de persistencia/errores.

**Diseño para Caparazón:**
1. **Catálogo puro** (`modules/secondmenu/config/ConfigCatalog.js` o
   `ShellConfig.js`): array de categorías/tarjetas/filas con `id`, `category`,
   `title`, `subtitle`, `keywords`, `synonyms`, `control`, `options`, `min/max`,
   `default`, `availability` (p. ej. solo si hay batería/WiFi) y `write`
   (clave de `caparazon-wm`); sin lógica QML. Las 5 tarjetas actuales y sus
   controles se conservan (`tests/test_config_panel_design.py` exige títulos y
   componentes) para no romper la UI; se añaden categorías nuevas:
   **Notificaciones**, **Batería/Energía**, **Configs rápidas**, **Lanzador**,
   **Portapapeles**, **Notas**, **Escritorio/Widgets**, **Rendimiento**,
   **Sonido** y **Acerca de**.
2. **Buscador** (`ConfigSearch.js` + campo en `ShellConfigPanel.qml`): plegado
   de acentos (español), minúsculas, coincidencia por palabras y frase,
   sinónimos (`wifi/red`, `batería/energía`, `dnd/no molestar`, `dock/barra`,
   `tema/apariencia`, `sonido/audio`, `notificación/aviso`), orden por
   relevancia y agrupación con migas «Categoría › Tarjeta › Fila»; navegación
   con flechas/Enter/Esc y `Ctrl+F`/`/`; al elegir, limpiar búsqueda, hacer
   scroll a la tarjeta y resaltar la fila un instante. Sin resultados:
   sugerencias de categorías cercanas. Tests Node con harness como
   `tests/support/*`.
3. **Capa de escritura** (`integration/bin/caparazon-wm.py` subcomandos
   `config get/set/reset` o dominios `ui`, `notifications`, `battery`,
   `quickstate`, `widgets`, `scenes`): escritura atómica + bloqueo +
   validación de rangos; las filas leen el valor actual con `FileView` y
   escriben al cambiar; estados «Guardando/Guardado/Error» y reintento; para
   cambios de escala/posición que requieran reinicio, avisar como ya hace la
   tarjeta Escala. Undo: pila en memoria de los últimos cambios (valor
   anterior/nuevo) y botón «Deshacer»; reset por tarjeta a defaults.
4. **Nuevas opciones reales** (no placeholders): umbrales/test de batería,
   DND críticas/imágenes/duración, sonidos por evento, persistencia de
   `quickstate`, opciones de widgets/visualizador, lanzador (ocultas/favoritas,
   snippets/quicklinks), portapapeles (fijar/OCR/limpiar), modo juego,
   suspensión; las que dependen de KDE (pantallas, teclado, atajos, tapa,
   idle, compositor) **no se añaden**; se enlaza a Configuración de KDE si
   acaso con un texto informativo.

**Archivos:** `modules/secondmenu/ShellConfigPanel.qml` (puede dividirse en
`ConfigDashboard.qml` + buscador), nuevo `modules/secondmenu/ConfigSearch.js`
y `ConfigSearchBar.qml` si se quiere componente, `ConfigCard.qml` (resaltado),
`PanelSettings.qml`/`ThemeStyle.qml`/`MusicSettings.qml` (lectura),
`integration/bin/caparazon-wm.py`, tests `tests/test_config_panel_design.py`,
nuevo `tests/test_config_search.py` + harness JS.

**Dependencias:** ninguna nueva. **Esfuerzo:** medio. **Estilo:** tarjetas
`Theme.chip`, sin transparencias, un solo `Flickable`, controles existentes;
campo de búsqueda 44 px en táctil; no `QtQuick.Controls`.

### Top 3 — Configs rápidas táctiles y completas + personalización

**Por qué:** es el panel más usado en ROG Ally y en el commit base tiene
carencias funcionales: WiFi sin contraseña/olvidar, Bluetooth sin
olvidar/confiar, audio sin mezclador por app, brillo único global, sin tiles
ocultables/reordenables, sin micrófono muteado, sin modo juego, sin persistencia
de DND/Despierto (parte ya iniciada en el árbol de trabajo: contraseña/olvidar
WiFi, olvidar/emparejar BT, mezclador por app, protección auditiva y
`quick.json`; ver §3.3 y §3.9). Ryoku resuelve todo eso en
`ControlsConnections`, `ControlsLevels`, `MixerDrawer`, `SystemWifiPage`,
`SystemBluetoothPage`, `SidebarState` y los esquemas
`quick-settings`/`wifi`/`bluetooth`; además ofrece bloques ocultos que no se
instancian y edición de disposición. Lo que falta en Caparazón es sobre todo:
red oculta/portal, confiar/desconfiar BT, brillo por monitor, tiles
ocultables/reordenables, micrófono muteado, Modo juego y pulido táctil.

**Diseño para Caparazón (por fases):**
- **Fase A (bajo riesgo):**
  - Persistir DND/Despierto/Modo juego en `quickstate.json` (Top 9);
    `quick.json` ya guarda DND/Despierto en el árbol concurrente, extenderlo con
    `gameMode`/`keepAwakeSince`/`gameDndPrev` y estados de Configs rápidas.
  - Añadir tile «Micrófono» (mute) reutilizando `Audio.source.audio.muted`, y
    tile «Juego» (Top 9). Mantener estilo `QuickMiniTile`/`QuickTile` y tamaños
    táctiles ≥44 px.
  - Hacer configurables las mini-tiles (visibilidad y orden; guardar en
    `quick-settings.json` vía `caparazon-wm`), con modo edición accesible desde
    Configs o pulsación larga en una tile; reset a disposición por defecto.
    No instanciar tiles ocultas (mismo patrón de coste cero de Ryoku).
- **Fase B (WiFi/BT: completar lo iniciado):**
  - `WifiNetworkMenu.qml`: ya tiene campo de contraseña inline
    (`TextInput` con `echoMode: Password`, `connectWithPsk`) y «Olvidar» con
    confirmación; **añadir** red oculta (SSID manual), estados
    conectando/error más claros, portal cautivo si es viable y revisar que la
    contraseña no se pase por argv ni se registre (Quickshell lo maneja en
    proceso). Para red oculta/portal, `caparazon-wm.py` puede usar `nmcli`
    (presente en host) con contraseña por stdin/secret agent, nunca por argv.
  - `BluetoothDeviceMenu.qml`: ya tiene «Olvidar» (doble confirmación) y
    «Emparejar» (`BluetoothDevice.pair`); **añadir** «Confiar/Desconfiar»
    (`trust/untrust`; `device.trusted` si existe, fallback `bluetoothctl`),
    estados de error de emparejamiento y cancelación; conservar batería/iconos.
- **Fase C (audio y brillo: completar lo iniciado):**
  - **Mezclador por app**: ya está en `AudioDeviceMenu.qml` (streams de salida
    y entrada con slider/mute). **Añadir** icono/nombre de app si se desea,
    plegado/expansión para no alargar demasiado el menú en táctil y revisar
    `preventStealing` en los sliders dentro del panel; falta códec/perfil BT
    (opcional, no prioritario). Patrón de Ryoku `MixerDrawer`/`SoundPage`.
  - **Brillo por monitor**: extender `caparazon-wm brightness` con listado y
    selección por salida (`--list`, `--output <nombre>`), usando backlight
    sysfs para interno y `ddcutil` para externos (ambos disponibles); en
    `QuickSettingsPanel.qml`, slider general + selector/expansible por monitor
    (o drawer) con sincronización opcional. Fallback al comportamiento actual.
- **Fase D (pulido táctil):**
  - Revisar que las tiles/expansiones tengan áreas ≥44 px; mantener
    pulsación larga para abrir submenús; evitar hover-only; textos con elipsis.
  - Opcional: acción de captura directa (full/region/ventana) y grabación en
    la rejilla si se quiere reducir pasos; OCR/notas como accesos si se
    implementan Top 5/10.
  - El menú de energía conserva su despedida actual; solo añadir «Suspender»
    (Top 9) con el mismo patrón, sin reemplazar la confirmación existente.

**Archivos:** `modules/secondmenu/QuickSettingsPanel.qml`,
`QuickTile.qml`/`QuickMiniTile.qml`/`QuickSlider.qml`, `WifiNetworkMenu.qml`,
`BluetoothDeviceMenu.qml`, `AudioDeviceMenu.qml` (+ nuevo `AudioMixerPanel.qml`),
`PanelSettings.qml` (o nuevo `QuickSettingsState.qml`),
`integration/bin/caparazon-wm.py`, tests `tests/test_quick_settings_qml.py`,
`tests/test_wifi_networks.py`, `tests/test_bluetooth_device.py`,
`tests/test_touch_controls.py`, nuevos tests de CLI/helpers.

**Dependencias:** `nmcli`, `bluetoothctl`, PipeWire, `ddcutil` (todos en el
host), sin root. **Esfuerzo:** medio. **Riesgo:** no filtrar contraseñas a
argv/logs; DDC/CI puede tardar (leer de forma asíncrona y cachear, como Ryoku
`ControlsLevels`); no duplicar Ajustes de KDE (VPN/DNS/Tailscale/red cableada
avanzada quedan fuera).

### Top 4 — Widgets de escritorio + modo edición táctil

**Por qué:** Caparazón solo tiene el visualizador de audio en capa Bottom. Ryoku
demuestra que un host de widgets ligero (capa Bottom, input solo en widgets,
por monitor, drag/resize/lock/scale, opciones y editor) convierte el escritorio
en algo útil y táctil sin tocar el wallpaper. En ROG Ally, widgets pequeños y
legibles (reloj, progreso del día, notas, clima, stats, música) son valiosos.

**Diseño para Caparazón (sin Stage ni wallpaper propio):**
1. **Host** (`modules/desktop/DesktopWidgets.qml` por pantalla con
   `Variants`): `PanelWindow` en `WlrLayer.Bottom`, `exclusionZone` como
   `DesktopVisualizer.qml` (`-2`), `focusable: false`, con `mask: Region`
   que cubra **solo los widgets** (no el wallpaper vacío) para no interceptar
   clics ni el menú contextual de Plasma. Alternativa: si KWin no deja recibir
   input en Bottom de forma fiable, usar una capa overlay transparente con
   máscara solo en widgets y `ExclusionMode.Ignore` (probar en Plasma 6.7).
   No reservar espacio ni tapar barra/dock.
2. **Store** `~/.config/caparazon/widgets.json` (con escritura por
   `caparazon-wm`/helper): por monitor `{enabled, x, y, scale, locked,
   anchor, bg}` + opciones por widget; migrar/defaults tolerantes. Configurar
   desde Configs (Top 2) y menú contextual del widget.
3. **Widgets iniciales (fase 1, reutilizando servicios existentes):**
   - **Reloj** digital/minimal (hora/fecha, `Theme.fontUI`, tamaño configurable;
     sin 12 caras).
   - **Progreso del día** (anillo/arco, % del día; cálculo puro JS testeable,
     patrón `DayProgressWidget.qml`).
   - **Notas** (libreta Markdown/texto del Top 5; edición con foco temporal y
     `Escape` para soltar; no capturar teclado permanente).
   - **Clima compacto** (reutiliza `WeatherService.qml`; icono, temperatura,
     ciudad; sin nuevas APIs).
   - **Stats mini** (CPU/RAM/GPU/temp con datos de `ResourceMonitorService` o
     `SystemMonitorPanel`; 2–4 filas).
   - **Música mini** (portada/título/transporte con MPRIS; reutiliza lógica de
     `MusicPanel.qml`/`AlbumCover.qml`; puede convivir con `DesktopVisualizer`).
   - **Calendario** (opcional fase 2; puede reutilizar `CalendarPanel`/eventos
     Google y eventos locales del Top 9; no duplicar demasiado alto).
   - **Visualizador**: mantener `DesktopVisualizer` o integrarlo como widget
     con opciones (estilo/altura/opacidad) sin portar los ~20 estilos de Ryoku.
4. **Modo edición táctil** (`modules/desktop/WidgetEditor.qml` o modo dentro
   del host): activar desde Configs («Editar escritorio») o pulsación larga
   sobre un widget; mostrar marcos y asas de 44 px; arrastrar con umbral,
   escalar desde esquina, imán a rejilla/bordes/otros widgets, bloquear,
   opacidad/estilo (card/none), eliminar, añadir desde catálogo; deshacer/
   rehacer en memoria; salir con «Listo»/Escape. **No** interceptar clic
   derecho del escritorio vacío (KDE) ni portar iconos de escritorio, Stage,
   X-ray ni capas de recorte.
5. **Estilo:** superficies opacas `Theme.surface`/`Theme.chip` con borde
   `Theme.m3OutlineVariant` y radio `Theme.radius`; no texto «auto-tinta»
   dependiente del wallpaper (no tenemos acceso fiable al LWP de KDE); usar
   color de texto `Theme.text`/`Theme.textDim` y acento `Theme.m3Primary`.
   Sin `glass`/blur nuevos. Animaciones `Theme.durFast`/`Theme.dur`.

**Archivos:** nuevos `modules/desktop/{DesktopWidgets.qml,WidgetSlot.qml,WidgetMenu.qml,WidgetEditor.qml,WidgetsStore.qml,clock/*,dayprogress/*,notes/*,weather/*,stats/*,music/*}`,
`shell.qml` (montar por pantalla), `integration/bin/caparazon-wm.py`
(`widgets list|set|reset`), `ShellConfigPanel.qml` (tarjeta Escritorio),
tests de lógica pura (snap/placement) con harness Node y tests estáticos QML.

**Dependencias:** ninguna nueva; Quickshell `PanelWindow`/`WlrLayer.Bottom`,
servicios existentes. **Esfuerzo:** medio (host + 4–5 widgets); alto si se
añaden todos los widgets/editor avanzado. **Riesgo:** capa Bottom + input en
KWin (probar temprano con un prototipo mínimo); no bloquear el escritorio de
Plasma; no duplicar `DesktopVisualizer`; consumo de CPU (pausar animaciones si
no está visible/activo).

### Top 5 — Notas rápidas (panel + widget + archivos Markdown)

**Por qué:** Caparazón no tiene notas. Ryoku aporta un backend muy completo
(modelo de bloques, Markdown, plantillas, búsqueda, revisiones, exportación,
sync) y un widget de libreta de texto plano con autoguardado atómico
(`NotesWidget.qml`, debounce 400 ms). Para Caparazón conviene el subconjunto
ligero y táctil, no el editor de bloques/ink/cloud.

**Diseño para Caparazón:**
1. **Helper** `scripts/notes.py` (o subcomandos en `caparazon-wm.py`):
   `list`, `get`, `save`, `new`, `rename`, `delete`, `search`, `export`;
   almacenamiento `~/.local/share/caparazon/notes/index.json` + un `.md` por
   nota (`docs/<uuid>.md` o `<slug>.md`) con título derivado de la primera
   línea; escritura atómica + `flock`; límites de tamaño; nombres saneados;
   búsqueda sin acentos con `unicodedata` sobre título/texto; devuelve una
   línea JSON; nunca lanza excepciones sin capturar. Compatible con archivos
   Markdown editables fuera de la shell.
2. **Panel** `modules/secondmenu/NotesPanel.qml`: nueva categoría «Notas» en
   `SecondMenu.qml` (rail existente; mantener las 5 categorías actuales y
   añadir esta o acceder desde Configs si se prefiere no tocar el rail) con
   lista + búsqueda + botón «Nueva» + editor `TextEdit`/`TextArea` (QML básico,
   sin `QtQuick.Controls`), autoguardado debounce ~400–600 ms y flush al salir,
   título editable, borrar con confirmación, «Markdown» simple (texto plano;
   fase 2: vista previa mínima de encabezados/listas sin editor enriquecido).
   En táctil: botones ≥44 px, teclado manejado sin robar foco al cerrar,
   `preventStealing` si hay scroll interno.
3. **Widget** (parte del Top 4): libreta con el mismo helper, edición con foco
   temporal, `Escape` suelta foco, `Ctrl+Enter`/botón guarda; tamaño
   configurable; nunca escribe directo con `FileView`.
4. **Lanzador** (opcional, Top 6): prefijo/entrada «nota <texto>» o acción
   «Nueva nota» que crea una nota rápida; no hace falta búsqueda de notas en
   el lanzador en fase 1.
5. **Estilo:** `Theme.chip`/`Theme.surface`, tipografía `Theme.fontUI` 13–15,
   radios `Theme.radius`, sin transparencias; lista con chips como el resto
   del submenú.

**Archivos:** nuevo `modules/secondmenu/NotesPanel.qml`, `scripts/notes.py`
(o `integration/bin/caparazon-wm.py`), `SecondMenu.qml` (categoría/loader),
`PanelSettings.qml` (si se recuerda última categoría), widget en Top 4,
`ShellConfigPanel.qml` (opciones de notas), tests `tests/test_notes.py` y
QML estático.

**Dependencias:** `python3` (ya está); sin root. **Esfuerzo:** medio (bajo si
solo panel + archivos; widget añade poco). **Riesgo:** no escribir desde QML;
no perder cambios por recarga (flush en blur/cierre); nombres de archivo
seguros; límites de tamaño.

### Top 6 — Lanzador ampliado (proveedores, acciones, web, ventanas, medios, snippets, `qalc`, `fd`)

**Por qué:** el menú central de Caparazón ya es bueno en apps/emojis/portapapeles,
pero Ryoku convierte el lanzador en una paleta de comandos real:
proveedores desacoplados, acciones del sistema, web con bangs, ventanas
abiertas, medios, snippets, `qalc` y `fd` con ámbitos. El host ya tiene
**`qalc` y `fd` instalados**, por lo que las mejoras de mayor valor son
factibles sin dependencias nuevas.

**Diseño para Caparazón (respetar prefijos actuales):**
Caparazón usa `<` emojis, `=` calculadora, `>` portapapeles, `/` archivos
(`AppMenuLogic.parseQuery`). **No cambiar esos prefijos**; añadir:
- `?` búsqueda web: `? consulta`, `!yt`, `!w`, `!gh`, `!wiki`, etc.; Enter abre
  `xdg-open` con URL; opcional instant answer DDG con `curl` y timeout solo
  cuando se escribe `?` (privacidad: no consultar red en búsquedas normales).
- `!` acciones del sistema (o `:` si se prefiere): catálogo estático JS con
  `id`, nombre, descripción, icono, categoría, `argv`/acción IPC y
  disponibilidad: abrir/cerrar Configs, Configs rápidas, portapapeles, notas,
  bloquear sesión, captura pantalla/ventana/región, iniciar/detener/pausar
  grabación, perfil energético siguiente, luz nocturna siguiente, DND,
  Despierto, Modo juego, suspender, OCR/selector de color si existen, recargar
  shell, comprobar actualizaciones. **Ejecutar con argv** (`Process`/helper),
  nunca concatenar shell con la consulta; no acciones destructivas sin
  confirmación (nada de `kill` de ventanas en v1).
- `**Comportamiento por consulta**`: al buscar sin prefijo, además de apps,
  mostrar filas de medios (si la consulta coincide con palabras `música`,
  `play`, `pause`, `next`, `prev` o con el título/artista actual), ventanas
  abiertas (reutilizar `ActiveWindowService.windows`/`caparazon-wm windows`,
  enfocar con `KWinWindowAction`/`window-action` o `Quickshell` si ya se usa en
  el dock), archivos recientes opcional y snippets/quicklinks.
- **Calculadora:** proveedor async que llame `qalc -t` con debounce 180–250 ms
  y caché; fallback `Calculator.js` actual; normalizar `×`/`÷`, `x` entre
  operandos y `% of`; Enter copia el resultado; mostrar expresión y resultado.
- **Archivos:** sustituir `find` por `fd` (presente) con `--hidden` controlado
  y exclusión de `node_modules`/ocultos; añadir prefijos o filtros `/img`,
  `/vid`, `/dir` si se desea; mantener `/` general y resultados limitados (20)
  con debounce 120–150 ms; acción «Abrir carpeta» (revelar) además de abrir.
- **Snippets/quicklinks:** `~/.config/caparazon/launcher-snippets.json` y
  `launcher-quicklinks.json` (esquema simple tipo Ryoku: `name/keyword/body` y
  `name/url` con `{query}`); placeholders `{date}`, `{clipboard}`, `{query}`;
  copiar snippet al portapapeles; quicklink abre URL. Configurables en Configs
  (editor de lista simple o editar archivo, indicando ruta).
- **Vista de detalle:** extender el panel derecho actual de apps para mostrar
  icono/título/descripción/acciones de cualquier fila; acciones rápidas con
  `Ctrl`/pulsación larga o botón; mantener navegación por teclado y `InputMode`
  (ratón vs teclado) y añadir `Alt+1..9` para primeros resultados.
- **No portar:** `gpk` (ausente/SteamOS inmutable), radio/YouTube (red,
  dependencias), scripts rofi (ejecución de usuarios), paquetes, variantes de
  diseño. Un proveedor de scripts puede quedar como opción avanzada con
  confirmación explícita en el futuro.

**Archivos:** `modules/appmenu/{AppMenu.qml,AppMenuLogic.js,Calculator.js}`,
nuevos `modules/appmenu/providers/{launcher.js,actions.js,snippets.js,web.js,calc.js,media.js,windows.js}`
(o un `LauncherSearch.js` puro + llamadas QML), `QuickSettings`/ShellConfig
para ajustes, `integration/bin/caparazon-wm.py` para acciones, tests
`tests/test_appmenu_*`, nuevos tests Node de ranking/routing/expansión.

**Dependencias:** `qalc`, `fd`, `curl`, `xdg-open` (todos presentes), sin root.
**Esfuerzo:** medio-alto (fases: Fase 1 acciones + web + qalc + fd + ventanas =
medio; Fase 2 snippets + detalle = medio). **Riesgo:** no romper prefijos
actuales ni el modo búsqueda actual; no filtrar consultas web sin `?`; no
ejecutar shell arbitrario; rendimiento (debounce, caches, solo lanzar procesos
si hay texto útil).

### Top 7 — Portapapeles enriquecido (imágenes/archivos, fijar, alias, borrar/deshacer, búsqueda, OCR opcional)

**Por qué:** en ROG Ally se copian capturas/imágenes y URLs con frecuencia; hoy
Caparazón pierde todo lo que no sea texto UTF-8 (el watcher descarta `\0`), no
permite fijar ni borrar entradas individuales. Ryoku demuestra el patrón:
historial persistente, tipos detectados (texto, enlace, color, comando, código,
archivos, imagen, binario), miniaturas, búsqueda por palabras, favoritos que
sobreviven a limpiar, borrar con undo y OCR de imágenes bajo demanda.

**Diseño para Caparazón:**
1. **Almacén** (`scripts/clipboard_store.py` o extender `clipboard-watch.py`):
   índice JSON con campos `{id, kind, text, path, mime, ts, pinned, alias, thumb,
   w, h, size, ocrText}`; retrocompatible con `{text, ts}` actual; imágenes en
   `~/.cache/caparazon/clipboard-images/<hash>.<ext>` (límite p. ej. 10 MiB por
   entrada, 100 entradas, no fijadas 50–100; fijadas no se podan); archivos
   vía `text/uri-list` (lista de rutas); dedupe por hash/contenido; escritura
   atómica + lock.
2. **Captura MIME:** `clipboard-watch.py` debe detectar tipos disponibles
   (`wl-paste --list-types`) y guardar texto/URL/imagen/archivos; estrategia
   simple: watchers separados en `ClipboardHistoryService.qml` para texto
   (`wl-paste --watch`) y tipos binarios/imagen (`wl-paste --type image/png
   --watch` o sondeo ligero mientras la sesión está activa; verificar
   comportamiento de `wl-paste --watch` con `--type` antes de implementar).
   Leer bytes por stdin sin decodificar a UTF-8 y guardar imagen por helper
   Python (no QML); `wl-copy --type image/png < archivo` para copiar imágenes.
3. **Modelo/UI:** `ClipboardHistoryService.qml` expone `kind`, `path`, `mime`,
   `pinned`, `alias`, `thumb`, `ocrText`; `AppMenu.qml` vista Portapapeles
   (ya existente) añade: búsqueda por palabras con plegado de acentos y
   metadatos (sin imágenes aún), chips/filtros Todos/Fijados, estrella/fijar,
   alias (edición inline), borrar con undo de 5 s (o confirmación), limpiar
   no fijados con confirmación, abrir enlace (`xdg-open`), abrir carpeta de
   archivo, copiar imagen/texto, vista de detalle con miniatura grande y
   metadatos; mantener fila actual de 140 px o rehacer con `Theme` tokens.
   Añadir acción «Limpiar selección actual» si `wl-copy --clear` funciona.
4. **OCR de imágenes (fase 2, opcional):** tesseract con datos de idioma del
   usuario; ejecutar solo al abrir el portapapeles y hasta 2 min después de
   cerrar; almacenar texto; botón «Copiar texto»; no bloquear UI. En el host
   faltan `eng`/`spa` (solo `afr`/`osd`): detectar y avisar/descargar datos al
   directorio de usuario.
5. **Configs:** fijar límite/tamaño, activar OCR de imágenes, limpiar historial
   ahora, limpieza semanal opcional.

**Archivos:** `modules/appmenu/clipboard-watch.py`, `ClipboardHistoryService.qml`,
`AppMenu.qml`, nuevo `scripts/clipboard_store.py` (o en `caparazon-wm.py`),
`ShellConfigPanel.qml`, tests `tests/test_clipboard_preview_image.py`, nuevos
tests de watcher/JSON/migración.

**Dependencias:** `wl-paste`/`wl-copy` (presentes en `~/.local/bin`), Python;
OCR opcional `tesseract` + datos de idioma en directorio de usuario; sin root.
**Esfuerzo:** medio. **Riesgo:** watchers de `wl-paste` y portapapeles KDE;
no capturar contraseñas/secretos de más (no hay API de exclusión estándar;
mantener límites y borrado fácil); no romper formato existente.

### Top 8 — Escenas/perfiles de escritorio (sin importar estilos de terceros)

**Por qué:** Ryoku resuelve la personalización completa con subshells, presets
y rices, pero Caparazón debe **conservar su base** MambaNegra/Nothing; además no
tiene tienda ni QML de terceros. La parte reaprovechable es el concepto de
**preset/escena**: guardar y aplicar un conjunto coherente de ajustes de
Caparazón para usos distintos (ROG Ally táctil, escritorio, ahorro, noche), con
restauración y sin tocar KDE.

**Diseño para Caparazón:**
1. **Helper** `scripts/scenes.py` o subcomandos `caparazon-wm scene list|save
   <nombre>|apply <nombre>|delete|rename|export|import`. Cada escena es una
   carpeta `~/.config/caparazon/scenes/<id>/scene.json` con copias de un
   **conjunto seguro y explícito** de ajustes: `style.json` (paleta y auto),
   `settings` de Caparazón (barra/dock posición/modo/visibilidad/por monitor,
   quicksettings tiles/orden, música `music-panel.json`, `meters.json`,
   `sound.json`, `quickstate.json`, `widgets.json` del Top 4, `notifications`
   opciones, `battery` umbrales, `visualizer`). Excluir siempre:
   credenciales/URLs de calendarios (`calendar.json`), redes WiFi, datos de
   clima/ubicación sensible si se quiere portabilidad, `dock.json` pinned apps
   (opcional aparte), archivos de estado del host. Aplicar con escritura
   atómica y validación; tras aplicar, los `FileView` vigilados recargan solos;
   si cambia la escala (`scale.env`), avisar de reinicio o reiniciar de forma
   controlada.
2. **Escenas integradas** (definidas en código, no archivos de usuario):
   - **«ROG Ally táctil»**: MambaNegra u OLED, modo manual o auto, barra
     superior dinámica, dock inferior dinámico, escala 100–125 % (la más
     cómoda según prueba en Ally), visualizador apagado o mínimo, notificaciones
     toast + DND off, Configs rápidas con tiles esenciales, vibración no
     aplica, sonidos activos.
   - **«Escritorio»**: paleta Material/Perla auto, barra superior anclada o
     dinámica, dock dinámico, visualizador de fondo en barras/ondas suave,
     widgets de escritorio activos.
   - **«Ahorro»**: MambaNegra/OLED, auto-hide, visualizador/animaciones de
     música apagados, DND off, perfil energético ahorro (si el usuario lo
     elige), Top 9 en estado de bajo consumo.
   - **«Noche»**: MambaNegra/OLED, luz nocturna suave (vía `caparazon-wm`),
     sonidos de notificación bajos, DND opcional.
3. **UI** en `ShellConfigPanel.qml`: tarjeta «Escenas» con lista, «Guardar
   actual» (pide nombre con `TextInput` táctil), «Aplicar», «Renombrar»,
   «Borrar» (confirmar), «Restablecer integradas», y estado/errores; sin
   diálogos de archivo ni QML escribiendo.
4. **Estilos de barra:** no portar Orpheus/Kairos/Lithic. Dentro del lenguaje
   Caparazón se pueden ofrecer variantes de escena con posición/modo de barra,
   módulos de barra visibles/ocultos (si se implementa editor de módulos),
   escala, tiles de Configs rápidas, visualizador y widgets; y opcionalmente
   «estilo compacto» (menos elementos, tipografía/tamaño táctil) sin cambiar
   los tokens de color base. Cualquier opción de barra/dock nueva debe entrar
   en el catálogo de Top 2 y en las escenas.

**Archivos:** nuevo `scripts/scenes.py` (o `integration/bin/caparazon-wm.py`),
`modules/secondmenu/ShellConfigPanel.qml` (tarjeta Escenas), lectores
existentes `ThemeStyle.qml`, `PanelSettings.qml`, `MusicSettings.qml`,
`ResourceMonitorService.qml`; tests `tests/test_scenes.py` (lista segura,
exclusión de secretos, roundtrip, aplicar/borrar).

**Dependencias:** `python3`; sin root. **Esfuerzo:** medio (bajo si solo
guarda/aplica los JSON actuales). **Riesgo:** no incluir secretos/URLs;
escritura atómica; validar JSON y no dejar la shell en estado inválido;
coordinar con `ThemeStyle.setAutoStyle`/reloads; no tocar `kwinrc` ni
configuración de KDE.

### Top 9 — Rendimiento, Modo juego, energía, suspensión y persistencia de estado

**Por qué:** SteamOS/ROG Ally es portátil y se suspende/reanuda
constantemente; hoy `ResourceMonitorService` y los watchers corren siempre, DND
y «Despierto» no persisten, no hay Modo juego ni hook de suspensión, `PowerMenu`
no tiene «Suspender» y los umbrales de batería son fijos. Ryoku aporta un
patrón muy claro: `Flags.qml` persistente, `Perf.qml` que pliega entradas
(low power, perfil, batería, Game Mode, presencia oscura, reduce motion),
`Presence` para pausar samplers, `SuspendManager`/logind y batería configurable.
No portar lo que depende de hardware/root/Compositor (tuning CPU, MUX,
límite de carga, 60 Hz, teclado, tapa, idle).

**Diseño para Caparazón:**
1. **Persistencia `quickState`:** `~/.config/caparazon/quickstate.json` con
   `{doNotDisturb, keepAwake, gameMode, gameDndPrev, keepAwakeSince}` vía
   `caparazon-wm state get/set` (atómico + lock). Al arrancar `shell.qml` carga
   el estado; `IdleInhibitor` se activa si `keepAwake`; DND se aplica al chip,
   sonidos y toasts (Top 1); al activar Modo juego guardar `gameDndPrev`, poner
   DND y restaurar al salir; si el usuario cambia DND durante juego, decidir
   semántica (Ryoku restaura el previo; documentar).
2. **Modo juego** (tile en Configs rápidas y ajuste en Configs):
   - Requiere/usa perfil energético `performance` vía `caparazon-wm
     power-profile --set performance` (funciona SteamOS/Solid/ppd) guardando el
     perfil previo para restaurar al salir; si falla, mostrar error y no dejar
     el flag a medias.
   - Pausa/oculta `DesktopVisualizer`, `Spectrum`/`Marea` (o al menos su
     alimentador `spectrumfeed.py`/cava; verificar `SpectrumFeed.qml`) y el
     muestreo de recursos a intervalo lento/off; suspende notificaciones no
     críticas (DND ya lo hace; críticas retenidas como Ryoku) y reduce
     animaciones/efectos de la shell (sin tocar KWin).
   - En Ryoku el modo juego se rechaza en batería; para Ally conviene permitirlo
     con aviso (o configurable) porque el uso típico es en batería; no copiar la
     restricción a ciegas.
   - Estado persistente; al salir restaurar perfil previo, DND previo,
     visualizador/música y sampler.
3. **Ahorro y pausa de sondeos:**
   - `ResourceMonitorService.qml`: exponer `setActive(owner, bool)` con
     contador de consumidores (barras visibles/panel Sistema abierto) o al menos
     `setPaused(bool)`; detener realmente el `Process` (`sampler.running =
     false`) cuando no se necesite (barra auto-oculta sin panel, suspensión,
     modo juego/ahorro) y reanudar con muestra inmediata; conservar historial.
     Alternativa conservadora: bajar frecuencia a 1 muestra/5 s sin consumidor
     visible; lo importante es no heredar el sondeo continuo cuando la barra
     está oculta o el equipo duerme. Coordinar con `SystemMonitorPanel`,
     `ResourceMonitor.qml` y hero de Configs rápidas.
   - `SpectrumFeed`/`cava`/`DesktopVisualizer`: pausar/reanudar con la
     reproducción y con Modo juego/ahorro; no dejar cava corriendo en silencio
     (Ryoku mide esto en `docs/performance.md`: un solo consumidor, parar en
     silencio).
4. **Suspensión y reanudación:** nuevo `modules/system/SuspendService.qml` (o
   `modules/bar/`): `gdbus monitor --system --dest org.freedesktop.login1
   --object-path /org/freedesktop/login1 --interface org.freedesktop.login1.Manager`
   filtrando `PrepareForSleep(true/false)` (verificar en host; alternativa
   `dbus-monitor --system`). Al suspender: pausar sampler, cava/visualizador,
   temporizadores de clima/calendario/notificaciones; al reanudar: esperar
   2–3 s, reanudar sampler y refrescar clima/calendario/perfil/batería/red/BT
   (los servicios Quickshell leen D-Bus; forzar `WeatherService.refresh()` etc. y
   quizá `caparazon-wm brightness/nightlight/power-profile`). No bloquear la
   sesión ni tocar tapa/idle (KDE/login1).
   - Añadir «Suspender» a `PowerMenu.qml` (`loginctl suspend` o `systemctl
     suspend`; probar en SteamOS; fallback con error visible). Mantener la
     despedida actual; añadir icono/acción en la fila de acciones (5 acciones
     puede necesitar ajuste de ancho en 128 px c/u en 1080p; medir en Ally
     1080p/720p).
5. **Batería configurable + acciones:** `BatteryAlertService.qml` lee umbrales
   de `battery` en Configs (aviso 5–50 %, por defecto 20; crítico 1–49 %,
   por defecto 10; enables separados), guarda `lastAlertThreshold` por sesión,
   no espamea al recargar, rearma al conectar cargador, botón «Probar aviso»;
   cuando exista Top 1, enviar notificación interna con acciones «Ahorro»
   (cambia perfil a `power-saver` si está disponible) e «Ignorar», urgencia
   crítica a 10 % y `replaceKey`; opción «críticas atraviesan DND» compartida
   con Top 1. Mantener el tooltip de tiempo restante que ya existe en
   `BatteryIndicator.qml` (no reimplementar).
   - Opcional bajo valor: sonidos de cargador/batería llena (sound.json eventos
     + `BatteryAlertService`/State). No portar carga límite/CPU/60Hz/teclado
     sin validar hardware/permisos.

**Archivos:** `shell.qml`, `modules/secondmenu/QuickSettingsPanel.qml`,
`modules/bar/PowerMenu.qml`, `modules/bar/BatteryAlertService.qml`,
`modules/bar/ResourceMonitorService.qml`, `modules/bar/resource-monitor.sh`,
`modules/music/DesktopVisualizer.qml`, `modules/music/Spectrum.qml`,
`modules/secondmenu/MusicPanel.qml`/`MareaVisualizer.qml`,
`modules/secondmenu/ShellConfigPanel.qml`, nuevo
`modules/system/SuspendService.qml` (o `modules/bar/SuspendService.qml`),
`integration/bin/caparazon-wm.py` (`state`, `battery`), tests
`tests/test_battery_indicator.py`, nuevos `test_quickstate.py`,
`test_suspend_service.py` (estático/CLI), `test_resource_monitor_output.py`.

**Dependencias:** `gdbus`/`dbus-monitor`, `loginctl`/`systemctl`, `python3`
(presentes); sin root. **Esfuerzo:** medio. **Riesgo:** parseo de señales
logind; no dejar procesos huérfanos; no pelear con KDE en suspensión; cambios
de perfil energético deben restaurar el perfil previo; no tocar KWin.

### Top 10 — OSDs táctiles + herramientas de captura (acciones, OCR, selector de color)

**Por qué:** Caparazón no da feedback visual de sus propios controles (sliders de
volumen/mic/brillo, grabación), no tiene OSD propio y las capturas/grabaciones
terminan en un toast efímero sin acciones. Ryoku aporta OSD pasivo por tipo
(volumen/mic/brillo/teclado/bloqueo) con gracia de arranque, volumen >100 %
resaltado, placement configurable y preview IPC; `ryoshot` y sus scripts
aportan OCR (tesseract) y selector de color (aunque su implementación KWin no
sirve tal cual); `ryoku-cmd-recording-saved` demuestra notificación con
acciones Open/Show folder/Copy path. El host ya tiene `spectacle`, `tesseract`,
`wl-copy` y `python3`; no tiene `grim/slurp/hyprpicker/zbarimg`.

**Diseño para Caparazón (por fases):**
1. **OSD pasivo de Caparazón** (`modules/osd/OsdWindow.qml`, `OsdLook.qml`,
   `OsdFeed.qml`): `PanelWindow` overlay por pantalla o solo pantalla activa,
   `exclusionMode: Ignore`, `keyboardFocus: None`, `mask: Region {}` (no
   interactivo), anclado cerca de la barra (top/bottom con margen seguro),
   visible al disparar y oculto tras ~1,6–2 s con animación
   `Theme.durFast`/`Theme.dur`. Tipos: volumen (0–150 %, color de exceso
   `m3Error` o `m3Primary` como el slider), micrófono (mute/icono), brillo,
   layout de teclado si se obtiene de KDE/XKB, bloqueo de mayúsculas opcional,
   y píldora de grabación (punto rojo/tiempo/pausa). Contenido: icono +
   barra rellena `m3Primary` sobre `Theme.chip`, valor numérico, etiqueta;
   superficie `Theme.surface`/`Theme.chip` opaca, radio `Theme.radius`, borde
   `m3OutlineVariant`; 220–260 px de ancho, altura ≥44 px. Disparar solo para
   cambios hechos desde Caparazón (sliders/tiles/acciones) o tras un toggle
   «OSD de Caparazón» en Configs, para **no duplicar el OSD de KDE**; mostrar
   gracia de arranque (no enseñar valores iniciales al login) y acción «Probar
   OSD» en Configs. Para táctil, si se quiere, un toque en el OSD (con máscara
   limitada) puede abrir Configs rápidas; por defecto pasivo para no robar
   toques.
2. **Indicador de grabación y acciones post-captura:** reutilizar/mejorar el
   temporizador de `Clock.qml` o la píldora OSD; al guardar captura/grabación,
   emitir notificación interna con acciones «Abrir» (`caparazon-wm open`),
   «Carpeta» (`xdg-open dir`), «Copiar ruta» (`wl-copy`), usando Top 1;
   conservar el toast inline como fallback si Top 1 no está aún. Sustituir
   `Clock.qml` toast por el centro cuando esté listo.
3. **OCR:** subcomando `caparazon-wm ocr [--lang ...]` (o `scripts/ocr.py`):
   `spectacle -b -n -r -o <tmp.png>` para selección de región (KDE), luego
   `tesseract <tmp.png> stdout -l <langs>` (sin bloquear UI; `Process`),
   portapapeles con `wl-copy` o devolver texto para `Quickshell.clipboardText`,
   salida JSON; detectar modelos en `tessdata` del sistema y en
   `~/.local/share/caparazon/tessdata`, avisar si falta el idioma y permitir
   instalar/colocar `eng`/`spa` en usuario (el host solo trae `afr`/`osd`);
   notificación con «Copiar de nuevo»/«Ver» o copia automática; tile/acción
   en Configs rápidas/lanzador/Configs. No bloquear hilo de UI.
4. **Selector de color:** `caparazon-wm color-pick` (o script) que capture la
   pantalla con `spectacle -b -n -f -o <tmp.png>` (o ventana/región), muestre
   un overlay QML de Caparazón con la captura y lupa; al pulsar, leer el píxel
   (decidir lector: Python + biblioteca disponible o decodificador PNG mínimo,
   o `QImage` desde helper; verificar qué hay en host; no usar
   `wlr-screencopy`/`hyprpicker`), mostrar HEX/RGB/HSV y copiar con acción
   «Copiar HEX/RGB/HSV» en notificación. Es medio esfuerzo; si el lector de
   píxel se complica, posponer manteniendo OCR + acciones.
5. **Fuera de v1:** anotaciones/Beautify completo, pin, subir, Lens, QR
   (`zbarimg` ausente), cámara (Ally sin webcam), overlay de teclas. Se pueden
   añadir después sobre la base de captura.

**Archivos:** nuevos `modules/osd/{OsdWindow,OsdLook,OsdFeed}.qml`,
`modules/bar/Clock.qml`, `modules/secondmenu/QuickSettingsPanel.qml`,
`ShellConfigPanel.qml`, `integration/bin/caparazon-wm.py` (`ocr`,
`color-pick`, `screenshot`/acciones), posible `scripts/ocr.py`,
`scripts/color_pick.py`; tests `tests/test_touch_controls.py`, nuevos
`tests/test_ocr.py`, `tests/test_osd.py`.

**Dependencias:** `spectacle`, `tesseract`, `wl-copy`, `python3` (presentes);
datos de idioma OCR en usuario (`eng`/`spa`) si se quieren esos idiomas; sin
root. `zbarimg` no está (no QR). `grim/slurp/hyprpicker` no aplican a KWin.
**Esfuerzo:** OSD + acciones = bajo-medio; OCR = medio; selector de color =
medio. **Riesgo:** no duplicar OSD de KDE; no capturar teclado; limpiar
archivos temporales; no ejecutar comandos con consultas del usuario sin argv
seguro; rendimiento de Spectacle/OCR.

---

## 5. Lo que NO conviene portar (o no aplica) y por qué

| Pieza de Ryoku | Motivo |
|---|---|
| Daemon Go `ryoku-shell`, CLI `ryoku`, `ryogami`, `ryoget`, `ryoseek`, `ryostore`, `ryostage`, `ryoku-hub`, `ryoku-power` | Caparazón tiene `caparazon-wm.py` + QML/Quickshell + Python; añadir daemons Go/binarios empaquetados rompe la filosofía de fork ligero y SteamOS sin root. |
| Subshells/bar styles de terceros (`Orpheus`, `Kairos`, `QS Bar`, `Ricelin`, `Dynamic Island`, etc.), 4 diseños Lithic/Material/Adwaita/Fluent, 57 paletas, `CutRect`, kanji decorativo | Caparazón debe conservar su estilo MambaNegra/Nothing y sus 5 paletas; no importar estética ni tokens ajenos. |
| Lockscreen `qylock`, SDDM, PAM, huella, llave de seguridad, face unlock, lock store designs | KDE Plasma/SteamOS ya bloquean sesión y gestionan PAM/greeter; duplicar puede romper seguridad/sesión. |
| Wallpaper `ryogami`: biblioteca, descargas, Wallpaper Engine, vídeo, transiciones (75 efectos), optimización WebP, paleta por workspace | KWin/Plasma gestionan el fondo; Caparazón ya deriva acento de KDE con matugen/accent-theme. |
| Stage: Depth/Parallax/Spatial, recortes, modelos ML (`rembg`, Depth Anything), X-ray, capas detrás/delante del wallpaper, parallax por música/ratón | Depende del wallpaper y de modelos pesados; no aplica a KDE y perjudica batería/almacenamiento. |
| Iconos de escritorio, carpetas/stacks, menú contextual sobre wallpaper vacío, selector de ventanas/overview | KDE Plasma ya los tiene; interceptar el escritorio vacío rompe la UX de Plasma. |
| Compositor/config de Hyprland/niri, layouts (dwindle/master/scrolling), reglas de ventana, keybinds del compositor, plugins Hyprland, Hyprdrive | KDE/KWin y niri configs alpha cubren su parte; no portar a KDE. |
| Ajustes de pantalla, teclado, ratón/táctil, animaciones de ventana, efectos de KWin, fuentes/iconos del sistema, idle/lid/botón de encendido, HDR/VRR/etc. | KDE Plasma/SteamOS son la fuente de verdad; duplicarlos crea conflictos. Solo añadir lo propio de Caparazón (barra, dock, Configs rápidas, widgets, notificaciones). |
| Tuning de CPU/EPP/platform_profile, límite de carga, ASPM, MUX/GPU discrete, perfiles de hardware | Requiere permisos/hardware específico y pruebas por modelo; KDE/SteamOS ya ofrecen perfiles. En Ally no asumir que existan las mismas interfaces que en el G14 de Ryoku. |
| Store/ryostore, perfiles de cuenta, rices de tienda, themes/fonts de tienda, receipts/rollback/snapshots, doctor/recovery/vault, Ryoku Account/badges/Card Studio | Modelo de distribución de Ryoku; Caparazón ya tiene su actualizador/guardián y no necesita cuentas, badges, generador de tarjetas ni catálogo de paquetes. |
| Plugins de shell `Ryoku.PluginKit` y hosts (bar glyph, frame popout, sidebar card, desktop widget plugin, store de terceros) | Alto esfuerzo y riesgo de seguridad (QML arbitrario, red, permisos); no es prioridad para Caparazón. Si se hace algún día, empezar por widgets declarativos locales. |
| Teléfono (KDE Connect + scrcpy/cámara/mic/llamadas/alarmas), dictado local (Parakeet/transcribe.cpp), IA/Asistente/Bots/Ryoni, Kit completo/descargas/typing test, Google Lens/upload a servicios externos | Fuera del alcance de un shell táctil para ROG Ally; alto esfuerzo, dependencias pesadas o privacidad discutible. La búsqueda web simple del lanzador es la única parte razonable a corto plazo. |
| `gpk`/paquetes, `package install`, `gpk` launcher | `gpk` no está en el host y SteamOS es inmutable; requeriría root/gestor de paquetes. |
| OSD/notificaciones replicando el OSD global de KDE sin control | KDE ya muestra OSD de volumen/brillo; un OSD de Caparazón debe ser opcional y acotado a acciones de la shell o a un toggle, para no duplicar. |
| Animaciones excesivas, transparencias/blur/glass nuevos, `QtQuick.Controls`, `Qt5Compat` masivo o shaders por widget | Contradicen `DESIGN.md` (superficies opacas, QML básico, rendimiento en Ally) y la regla de conservar el estilo actual. |

---

## 6. Dependencias y viabilidad en SteamOS / ROG Ally

Comprobación de solo lectura en el host (SteamOS, Plasma 6.7.3, KWin 6.7.3)
con `flatpak-spawn --host`:

| Herramienta | Estado en el host | Uso propuesto en Caparazón | Vía sin root |
|---|---|---|---|
| `nmcli` | `/usr/bin/nmcli` | Conectar WiFi con contraseña/red oculta y olvidar (Top 3) | Sí (NetworkManager del usuario/sesión) |
| `bluetoothctl` | `/usr/bin/bluetoothctl` | Emparejar/olvidar/confiar Bluetooth (Top 3) | Sí |
| `pactl`, `pw-cli`, `pw-dump` | Presentes | Mezclador por app / ecualizador opcional | Sí |
| `ddcutil` | `/usr/bin/ddcutil` | Brillo de monitores externos / por monitor (Top 3) | Sí (I2C del usuario; puede tardar) |
| `qalc` | `/usr/bin/qalc` | Calculadora con unidades/monedas en el lanzador (Top 6) | Sí |
| `fd` | `/usr/bin/fd` (`fdfind` no) | Búsqueda de archivos rápida y con ámbitos (Top 6) | Sí |
| `spectacle` | `/usr/bin/spectacle` | Capturas y OCR/selector de color basados en captura (Top 10) | Sí |
| `tesseract` | `/usr/bin/tesseract`, pero **languages: `afr`, `osd` solamente** | OCR (Top 10) | Sí, pero instalar/colocar `eng`/`spa` en `~/.local/share/caparazon/tessdata` (usuario) y detectar; sin root |
| `wl-copy` / `wl-paste` | `~/.local/bin/wl-copy`, `~/.local/bin/wl-paste` | Portapapeles enriquecido y copiar resultados (Top 7/10) | Sí (ya es dependencia de Caparazón) |
| `gdbus`, `dbus-monitor`, `loginctl`, `systemd-inhibit` | Presentes | Suspensión/reanudación, inhibir inactividad, presencia | Sí |
| `playerctl` | `~/.local/bin/playerctl` | Teclas multimedia/niri; MPRIS en QML | Sí |
| `jq`, `curl`, `ffmpeg` | Presentes | Helpers, clima, grabación/notificaciones | Sí |
| `xdg-open`, `notify-send` | Presentes | Abrir URLs/archivos, notificaciones internas/fallback | Sí |
| `gpu-screen-recorder` | No en PATH; Caparazón ya lo usa vía Flatpak/documentado | Grabación existente | Flatpak/usuario; no es nueva dependencia |
| `easyeffects` | No en PATH; Flatpak `com.github.wwmm.easyeffects` instalado | Ecualizador/EasyEffects opcional futuro | Sí vía `flatpak run --command=easyeffects ...` o wrapper; no prioritario |
| `zbarimg` | No instalado | QR/códigos de barras | No garantizado; posponer/opcional |
| `grim`, `slurp`, `hyprpicker` | No instalados | Scripts de Ryoku dependen de Hyprland; **no aplican a KWin** | Usar Spectacle/QML en su lugar |
| `qdbus6` | `/usr/bin/qdbus6` | Integraciones KDE puntuales si hicieran falta | Sí (pero preferir `caparazon-wm`) |
| `kdeconnect-cli` | `/usr/bin/kdeconnect-cli` | Teléfono (opcional/no prioritario) | Sí |
| `wtype`, `ydotool` | No instalados | Pegado de emoji/voz en Ryoku | Caparazón ya pega emoji vía portapapeles; no necesario |

Notas de viabilidad:

- **SteamOS inmutable:** todo lo propuesto vive en el repo
  (`modules/`, `scripts/`, `integration/bin/caparazon-wm.py`, tests) y en
  `~/.config/caparazon*`, `~/.cache/caparazon*`, `~/.local/share/caparazon*`.
  No se necesita `pacman`/`rpm-ostree`/root. Los datos de idioma OCR y
  visualizadores opcionales van a usuario.
- **KDE/Plasma:** usar los servicios Quickshell ya disponibles
  (`Notifications`, `UPower`, `Pipewire`, `Networking`, `Bluetooth`, `Mpris`,
  `IdleInhibitor`, `DesktopEntries`, `SystemClock`) y `caparazon-wm` para lo
  demás; no introducir `wlr-screencopy`, `wlr-data-control` ni `hyprctl`.
- **Capa overlay/Bottom en KWin:** Caparazón ya usa `WlrLayer.Overlay` en
  `PowerMenu.qml`/`SecondMenu.qml` y `WlrLayer.Bottom` en
  `DesktopVisualizer.qml`; validar con un prototipo mínimo el input en widgets
  de escritorio (máscara solo en widgets) y los toasts overlay pasivos antes de
  desarrollar todo.
- **No duplicar OSD de KDE:** comprobar en Plasma 6.7 cómo se comportan los
  sliders de Caparazón (¿KDE muestra OSD al cambiar volumen por PipeWire?); si
  duplica, limitar el OSD de Caparazón a cambios iniciados desde la shell o añadir
  switch en Configs.
- **Multi-monitor y auto-ocultado:** usar `ShellLayout.primaryScreen`,
  pantalla activa y `Variants`; los overlays no deben reservar zona exclusiva
  ni robar foco; los toasts/OSD deben respetar barra/dock y no dibujarse bajo
  ellos; no usar `screens[0]`.
- **Idioma y accesibilidad:** textos en español, controles con áreas táctiles
  ≥44 px, estados con texto además de color, navegación por teclado donde
  aplique; no depender de hover para acciones destructivas o menús.
- **Licencia:** Ryoku es GPL-3.0 y Caparazón también; aun así este levantamiento
  asume **reimplementación propia sin copiar código**. Documentar inspiración
  en README/CREDITS cuando se implemente (ya existe la fila de Ryoku en
  `README.md`).

---

## 7. Mapa rápido de referencias

### Ryoku (`/tmp/opencode/ryoku`)

- **Documentación:** `docs/ryoku.md`, `docs/launcher.md`, `docs/bar.md`,
  `docs/sidebars.md`, `docs/subshells.md`, `docs/hub.md`, `docs/stage.md`,
  `docs/power.md`, `docs/performance.md`, `docs/gamebar.md`, `docs/plugins.md`,
  `docs/store.md`, `docs/theming.md`, `docs/ui-ux.md`, `docs/ryogami.md`,
  `docs/vault.md`, `docs/profiles.md`, `docs/dictation.md`, `AGENTS.md`.
- **Entrada y servicios:** `ryoku/shell/quickshell/shell/{shell.qml,ShellBody.qml}`,
  `services/{Config,Notifs,OsdFeed,Capture,Recorder,Clipboard,Audio,Network,
  BluetoothPower,PowerProfiles,Battery,BatteryAlerts,Flags,Perf,Presence,
  Equalizer,Music,Media,Weather,Holidays,Events,SessionActions,LidPolicy,
  Toggles,ShellState,SidebarState,ScreenTime,Visualizer,StatsFeed,Sysinfo}.qml`.
- **Notificaciones:** `modules/notifications/{NotificationColumn,NotificationCard,
  NotificationLook,NotificationPopups}.qml`, `modules/notifications/designs/*`,
  `subshells/orpheus/qml/cards/NotificationsCard.qml`,
  `subshells/kairos/qml/quicksettings/{NotificationList,NotificationItem}.qml`,
  `subshells/kairos/qml/components/{HeadsUp,Notification}.qml`,
  `modules/bar/framebars/lib/notifs.js`.
- **OSD:** `modules/osd/{OsdWindow,OsdLook,OsdSource}.qml`,
  `modules/osd/designs/*`, `services/OsdFeed.qml`.
- **Configuración/Hub:** `ryoku/hub/quickshell/{Hub.qml,ShellBody.qml}`,
  `registry/{registry,summaries}.js`, `schema/*.js` (50 archivos, 974 filas),
  `pages/*.qml` (52 páginas), `components/{RowControl,SettingsPage,SearchResults}.qml`,
  `Singletons/{Changes,Settings}.qml`.
- **Widgets de escritorio:** `modules/desktop/{Desktop,WidgetSlot,WidgetInspector,
  WidgetMenu,DesktopPopupMenu}.qml`, `modules/desktop/README.md`,
  `modules/desktop/clock/*`, `calendar/*`, `music/*`, `aio/*`, `stats/*`,
  `weather/*`, `notes/NotesWidget.qml`, `dayprogress/*`, `shape/*`,
  `Singletons/Config.qml`, `options/*`; Stage en `modules/stage/*` y
  `ryoku/shell/quickshell/stage/*`.
- **Stage/editor:** `modules/stage/*`, `stage/modules/ii/editMode/*`,
  `docs/stage.md`.
- **Lanzador:** `modules/launcher/{Launcher.qml,catalog.json}`,
  `shared/providers/{apps,calc,find,web,actions,windows,media/mpris,radio,
  recent,snippets,script,packages}`, `shared/Singletons/{Dispatcher,
  LauncherConfig,Frecency}.qml`, `shared/lib/*`, `subshells/orpheus/qml/launcher/*`,
  `subshells/kairos/qml/launcher/*`.
- **Portapapeles:** `modules/clipboard/*`, `lib/clip.js`, `services/Clipboard.qml`,
  `docs/sidebars.md` (sección Clipboard), `hub/schema/clipboard.js`.
- **Captura/ryoshot:** `ryoku/shell/quickshell/ryoshot/*`,
  `modules/capture/*`, `services/{Capture,Recorder}.qml`, scripts
  `ryoku-cmd-{ryoshot,ocr,color-picker,qr-scan,record,recording-saved}`.
- **Notas:** `stage/services/{NotesService.qml,notes/*}`,
  `stage/scripts/notes/{notes_store,notes_export,keep_import,link_preview}.py`,
  `desktop/notes/NotesWidget.qml`.
- **Barra/dock/sidebar:** `subshells/orpheus/*`, `subshells/kairos/*`,
  `modules/bar/*`, `modules/dock/*`, `services/Dock.qml`, `services/Shells.qml`,
  `modules/sidebar/*`, `docs/bar.md`, `docs/sidebars.md`, `docs/subshells.md`.
- **Sistema/potencia/rendimiento:** `services/{BatteryAlerts,Battery,PowerProfiles,
  Perf,Presence,Flags,LidPolicy,SessionActions}.qml`, `scripts/ryoku-cmd-game-mode`,
  `ryoku/shell/scripts/ryoku-eq`, `ryoku/shell/scripts/ryoku-power` (en el repo
  completo), `ryoku/shell/quickshell/shell/modules/desktop/Singletons/Config.qml`.
- **Game bar:** `modules/gamebar/*`, `services/GameBarStore.qml`,
  `docs/gamebar.md`.
- **Plugins/Store/tema/bloqueo:** `docs/plugins.md`, `plugins/kit/*`,
  `docs/store.md`, `docs/theming.md`, `ryoku/lockscreen/*`, `ryoku/ui/*`.

### Caparazón Shell (`/home/deck/Documents/GitHub/caparazon-shell`)

- **Entrada y estado global:** `shell.qml` (NotificationServer, historial en
  memoria, `quickState`, IPC `menu`/`menu2`/`power`, visualizador, batería,
  portapapeles, recursos, workspaces).
- **Barra:** `modules/bar/{Bar,NotificationChip,Clock,BatteryIndicator,
  BatteryAlertService,PowerMenu,PowerProfile,ResourceMonitorService,
  resource-monitor.sh,Network,BluetoothIndicator,Volume,MicVolume,Tray,
  QuickSettingsButton,LauncherButton,Workspaces,ActiveWindow,MediaChip}.qml`,
  `BarSmartHide.js`, `KWinActiveTitle.js`.
- **Menú secundario/Configs rápidas:** `modules/secondmenu/{SecondMenu,
  QuickSettingsPanel,QuickTile,QuickMiniTile,QuickSlider,AudioDeviceMenu,
  WifiNetworkMenu,WifiNetworks.js,BluetoothDeviceMenu,BluetoothDevice.js,
  CalendarPanel,CalendarService,gcal.py,DayEvents,NotificationHistory,
  NotificationSoundSettings,ShellConfigPanel,ConfigCard,SettingSwitch,
  SettingSlider,SegmentedChoice,DropdownChoice,StepperInput,CompactToggle,
  ToggleRow,PositionPicker,ScalePicker,PanelSettings,MusicPanel,MusicSettings,
  LyricsService,WeatherService,weather.sh,SystemMonitorPanel,SessionService,
  session.sh,MonitorsPanel,KeyboardLayoutPanel,WindowStylePanel,
  WindowBehaviorPanel,NiriConfigsPanel}.qml/.js/.py/.sh`.
- **Menú central/portapapeles:** `modules/appmenu/{AppMenu,AppTile,
  AppMenuLogic.js,InputMode.js,Calculator.js,EmojiData.js,
  ClipboardHistoryService,clipboard-watch.py,PillButton,RailButton}.qml/.js/.py`.
- **Dock/música/tema/iconos:** `modules/dock/{Dock,DockApp,DockMenu,
  DockEntries.js,DockSmartHide.js,MusicWidget,MusicButton}.qml/.js`,
  `modules/music/{MusicSettings,Spectrum,SpectrumMath.js,DesktopVisualizer,
  MareaVisualizer,AlbumCover,VinylDisc,CassetteCover,spectrumfeed.py}.qml/.py`,
  `modules/profile/*`, `modules/icons/*`, `theme/{Theme,ThemeStyle,
  MatugenPalette,ShellLayout,SpectrumFeed,UpdateStatus}.qml`.
- **Integración/CLI/diseño/tests:** `integration/bin/caparazon-wm.py`
  (`detect`, `active-output`, `primary-output`, `monitors`, `workspaces`,
  `windows`, `power-profile`, `brightness`, `nightlight`, `screenshot`, `open`,
  `record`, `icon-theme`, `app-theme`, `kde-theme-sync`, `cursor-theme`,
  `keyboard-layout`, `window-style`, `window-behavior`, `logout`),
  `integration/bin/caparazon-shell-ipc.sh`, `packaging/{deps.py,
  install-deps.sh,steamos-runtime.sh,user-bootstrap.sh}`, `DESIGN.md`,
  `docs/ambxst-survey.md`, `tests/*`, `scripts/{playsound.sh,lyrics/lyrics.py}`.

---

## 8. Orden recomendado de implementación

1. **Base de estado y notificaciones (Top 1 + persistencia de Top 9):**
   centro de notificaciones + toasts overlay + acciones + historial/DND
   persistentes; un solo escritor (`caparazon-wm`) para `quickstate.json`,
   `battery.json`, historial. Reutilizar en batería/captura/grabación/OCR.
2. **Configs con búsqueda + opciones nuevas (Top 2) y persistencia de
   `quickState` + batería configurable + suspensión/Modo juego (Top 9):**
   da soporte a todo lo demás y mejora de inmediato la experiencia Ally.
3. **Configs rápidas completas (Top 3):** WiFi/BT, mezclador por app, brillo
   por monitor, tiles ocultables/ordenables, micrófono/juego.
4. **Widgets de escritorio + notas (Top 4 y Top 5):** empezar con reloj,
   progreso del día, notas, clima y stats; luego música/calendario.
5. **Lanzador ampliado (Top 6) y portapapeles enriquecido (Top 7).**
6. **Escenas (Top 8), OSD + OCR/color/acciones de captura (Top 10).**
7. **Extras P2/P3 (solo si hay demanda):** ecualizador PipeWire/EasyEffects,
   galería de capturas, anotación/Beautify, GameBar overlay (captura,
   rendimiento, recursos, audio, medios), estadísticas de uso, sonidos de
   cargador/batería/USB, snippets/scripts avanzados, widgets contribuidos.

Criterio de cierre: cada entrega debe añadir/actualizar tests estáticos/Node
(coherentes con la batería de `tests/`), respetar `DESIGN.md` (Theme tokens,
opacos, sin `QtQuick.Controls`, un solo `Flickable`), no requerir root ni
modificar configuración de KDE/KWin, y conservar el aspecto MambaNegra/Nothing
actual del shell.

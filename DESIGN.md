# DESIGN.md — Caparazón Shell

Estado: extraído del código existente el 2026-11-22. Este documento describe el sistema visual ya en uso; no propone un rediseño.

Caparazón Shell (GPL-3.0) conserva la base visual y la arquitectura QML de su
origen upstream, adaptada a KDE Plasma 6 Wayland. Todos los identificadores
técnicos usan la marca `caparazon-*` (`caparazon-wm`, `caparazon-shell.service`,
`~/.config/caparazon`, etc.); la procedencia legal está en [`FORK.md`](FORK.md) y
[`NOTICE`](NOTICE).

## Principios

- La fuente visual es `theme/Theme.qml` junto con los perfiles de `theme/StyleProfiles.js` y las superficies de `components/StyledSurface.qml`. Los componentes no inventan colores, tamaños ni animaciones nuevas.
- El submenú usa un solo `Flickable`; los paneles hijo crecen por `implicitHeight`. No se anidan scrolls.
- La interacción se construye con `QtQuick` básico: `Rectangle`, `Text`, `MouseArea`, `Grid`, `Column`, `Repeater` y el compartido `SegmentedChoice`. No se usa `QtQuick.Controls`.
- QML nunca habla con el sistema directamente para tareas de sistema: usa `caparazon-wm`/`caparazon` (backend Go que delega en KDE), los servicios de Quickshell o los ayudantes Go mínimos (`caparazon-wallpaper`, `caparazon-state`, `caparazon-kde-theme`).

## Color

Tokens de `Theme.qml`, todos opacos:

- Superficies: `m3Surface`, `m3SurfaceContainer`, `m3SurfaceContainerLow/High/Highest`.
- Texto: `m3OnSurface` (`Theme.text`), `m3OnSurfaceVariant` (`Theme.textDim`).
- Acento: `m3Primary`, `m3OnPrimary`, `m3Tertiary`.
- Bordes: `m3Outline`, `m3OutlineVariant` (`Theme.hairline`).
- Estado: `m3Error`, `m3ErrorContainer`, `m3OnErrorContainer`.
- Atajos usados por widgets: `chip = m3SurfaceContainerHigh`, `chipHover = m3SurfaceContainerHighest`.

Reglas:

- Fondo de panel: superficie del tema; selección fuerte: `m3SurfaceContainerHighest`.
- Elemento activo: borde de 2 px de `m3Primary` o relleno `m3Primary` con texto `m3OnPrimary`.
- Error: `m3Error`. Aviso o ayuda: `Theme.textDim`.
- El perfil por defecto (`caparazon`) mantiene superficies opacas. Los perfiles visuales pueden declarar degradados, tramas halftone, bordes y opacidades de fondo a través de `StyledSurface`; los widgets siguen sin inventar colores ni transparencias propias. La sombra y el glow viven en `Theme.qml`.

## Tipografía

- Familia: `Theme.fontUI` (`Noto Sans Display` por defecto; cada perfil visual puede elegir otra familia con respaldo del sistema); CJK: `Theme.fontJP`.
- Tamaños en uso: 11 px para ayuda/etiquetas, 13 px para controles y texto de lista, 15 px para cabeceras de categoría, 16 px para títulos de panel.
- Pesos: `Font.DemiBold` para cabeceras, títulos y selección; `Font.Normal` para el resto.
- El texto secundario usa `Theme.textDim` y `wrapMode: Text.WordWrap` cuando puede crecer.

## Forma y espacio

- Radio general: `Theme.radius`, derivado del perfil activo (`16` en caparazon, `14` en Liquid Glass, `8/12/24` en Fluent/Adwaita/Material, `0` en Dotsquared/Retro/Lithic). Segmentos: radio 12.
- Los perfiles con `corners: "cut"` (Lithic) dibujan chaflanes a 45° (`chamferPath` de `StyledSurface`) en lugar de esquinas redondeadas.
- Espaciado típico: 4 px entre listas, 6 px entre chips, 8 px dentro de controles, 10 px entre bloques del `Column` raíz.
- Alturas recurrentes: 22 px cabecera de categoría, 28 px fila de lista/chip/botón pequeño, 34 px botón principal, 44 px `SegmentedChoice`.
- Padding lateral: 8 px dentro de chips; 14 px global (`Theme.padH`) cuando aplique.
- Un separador de 1 px usa `Theme.m3OutlineVariant`.

## Iconografía

- **Familia lineal propia:** `assets/icons/line/*.svg` sigue una rejilla de
  24×24, trazo de 1,8 px con remates redondeados, sin rellenos ni gradientes y
  geometría inspirada en kanjis. Se tiñe con `Theme.iconTint*`/`m3OnPrimary` y
  se usa mediante `LineIcon`; el detalle de estilo y cómo añadir iconos vive
  en [`AGENTS.md`](AGENTS.md).
- **Logo:** `assets/caparazon-logo.svg` es un sello de tinta oscura (`#111318`)
  con aro sutil y el kanji 猫 de marca en blanco puro
  (`#ffffff`), vectorizado como path para no depender de fuentes. Se lee igual
  sobre fondos claros y oscuros.
- **Dock:** los iconos de app miden 29 px sobre un contenedor táctil de 44 px y se resuelven con `IconResolver.appIcon()` contra un índice de temas rectangulares (Papirus, Breeze, Adwaita, hicolor y exports de Flatpak) antes de caer al tema de la sesión, para no mostrar los glifos circulares de Tela-circle; el índice prioriza el icono de mayor rango (tema preferido, tamaño/vectorial) y `DockApp` pide `sourceSize` 128 px con `smooth`/`mipmap` + `Image` directo para que los SVG no se rastericen a 29 px y se vean pixelados con escalado 1.25/1.5. `DockRecolor.js` calcula un plan fraccional (colorización, brillo, contraste, saturación y halo) con el acento de la paleta; los estados son `idle`, `running`, `focused`, `hovered` y `pressed`, y el recoloreado se puede desactivar con `dockRecolor: false` o suavizar con `dockRecolorStrength` (0.2–1.0) en `dock.json`.
- **Iconos de menús y tarjetas:** 76 SVG lineales-kanji en `assets/icons/line/` cubren barra, lanzador, menú secundario, tarjetas de Configs y el icono de fondos; `ConfigIcon` y `RailButton`/`PillButton` prefieren `LineIcon` con respaldo del tema.
- **Barra:** los módulos viven en tres carriles libres (`left`, `center`,
  `right`) definidos en `bar.json`. El reloj se ancla al centro exacto de la
  barra (su caja, no el grupo entero) y se mantiene centrado al cambiar el
  ancho; cualquier módulo puede moverse entre carriles o reordenarse con drag
  & drop en modo edición. Mientras dura la edición, la propia barra muestra un
  botón táctil **Listo** que cancela el arrastre y apaga `BarLayout.editMode`
  sin cerrar el panel; al cerrar o cambiar de categoría también se apaga y
  desaparecen marcos y fantasma de arrastre. Las notificaciones se superponen
  junto al reloj en el lado con hueco libre, con ancho acotado, sin desplazarlo
  ni tapar otros módulos.

## Estilos visuales y fondos

- **Perfiles (`theme/StyleProfiles.js`):** 12 perfiles agrupados en Caparazón,
  7 inspirados en Ambxst (Dotsquared, Frutiger Aero, Frutiger Aqua, GNOME,
  Liquid Glass, Manga, Retro) y Lithic, Material,
  Adwaita y Fluent. Ambxst Default y Caelestiax se retiraron por ser
  equivalentes a Caparazón; la escena Sumi usa el perfil Caparazón con paleta OLED. Cada perfil define paleta
  (dinámica o fija), `roundness`/`corners`/`chamfer`, sombras, tipografía,
  forma de barra (`lip`, `contained`, `pill`), variante de dock (`default`,
  `floating`, `integrated`) y superficies por variante (`bg`, `popup`, `bar`,
  `dock`, `rail`, `card`, `chip`, `pane`, `common`) con relleno sólido,
  degradado lineal/radial o halftone, opacidad y borde. Además de las nueve
  superficies de panel, cada perfil define cuatro superficies de control
  (`focus`, `primary`, `primaryFocus`, `internalbg`) con su `itemColor` para
  que botones, toggles y chips sigan el tema activo.
- **`StyledSurface` (`components/StyledSurface.qml`):** pinta la superficie del
  perfil activo con `Canvas` (o la de `profileId` en vistas previas), respeta
  el radio/chaflán y no atenúa a los hijos. Barra, dock, menús, `ConfigCard`,
  raíles y el selector de estilos lo usan; caparazon conserva el labio (`GlassPath`)
  y el cristal clásicos del dock.
- **Colores de Ambxst:** `resolvePalette()` deriva los roles que usan los
  presets originales: `background` como base, `surface` = background teñido
  con `overBackground` al 10 %, `surfaceBright` al 20 %, `surfaceVariant`,
  `surfaceTint`, `over*`, `*Container` y `*Fixed`. Así los halftones de
  Dotsquared/Manga/Retro no colapsan al mismo color y Liquid Glass recupera
  el cristal radial `background → overBackground` / `overSurfaceVariant` con
  sus opacidades 0.3/0.2. `StyledSurface` reproduce el radial en coordenadas
  normalizadas y el halftone con celdas de `2 × dotMax` y radio `dotMax→dotMin`.
- **Selector unificado sin presets:** Configs → **Apariencia** reúne en una
  sola tarjeta tres pestañas independientes: **Forma** (barra, dock y
  esquinas, con `style.json` → `shapeBar`, `shapeDock`, `shapeCorners`),
  **Estilo visual** (los 12 perfiles con vista previa real) y **Paleta**
  (Material, OLED, Perla, Ghost, Mamba Negra y modo automático). Elegir un
  estilo no cambia la paleta ni la forma; elegir una paleta no devuelve el
  perfil a `caparazon`.
- **Fondos:** las carpetas no están fijas en código: se añaden con el selector nativo (`kdialog`/`zenity`) y se quitan desde `WallpaperPanel`, persistiendo en `wallpaper.json`; `theme/WallpaperSettings.qml` + `modules/wallpaper/` montan una
  capa `PanelWindow` en `WlrLayer.Background` por pantalla (sin foco ni
  entrada), con dos capas A/B para crossfade/zoom/deslizamiento, imágenes,
  GIF (`AnimatedImage`) y vídeo (`MediaPlayer` + `VideoOutput`, silenciado y
  en bucle), Ken Burns opcional y pantalla de respaldo oscura. El selector
  «Fondos» del menú secundario explora las carpetas configuradas mediante
  `caparazon-wallpaper scan`, que cachea miniaturas; `extract` obtiene la
  paleta con matugen (9 esquemas) o fallback ffmpeg/Go y escribe
  `colors-wallpaper-<paleta>.json`; `ThemeStyle.paletteSource` elige entre
  `accent` y `wallpaper`.
- **Forma por elemento:** Apariencia → Forma ofrece tarjetas con vista previa
  dibujada para elegir la barra (Labio, Contenida, Píldora o Del estilo) y el
  dock (Clásico, Isla, Integrado o Del estilo) de forma independiente; «Isla»
  es el nombre visible del dock flotante (`floating`, con alias `island` en
  `style.json`). Las esquinas y las cuñas de pantalla se eligen aparte.
- **Fondos en KDE Plasma:** el fondo elegido se sincroniza con
  `caparazon-kde-wallpaper` mediante el plugin QML de usuario
  `org.caparazon.shell.wallpaper` (instalado por `caparazon-kde-theme`), que pinta la
  imagen fija o el primer fotograma de respaldo; `modules/wallpaper/WallpaperLayer.qml`
  es el único motor de imagen, GIF, vídeo y transiciones Ax-Less de dos capas. Las superficies
  glass con forma Labio usan la silueta cóncava de `StyledSurface` corregida.
  Las escenas/presets dejaron de mostrarse en Apariencia; la forma se edita
  directamente en la pestaña Forma y el atajo **Modo Gaming** de SteamOS
  (`steamosctl switch-to-game-mode`, icono `gaming-return`) sigue en el dock
  de fábrica.

## Tema global de KDE

`integration/kde/` contiene los temas globales **Caparazón**, **Caparazón Claro** y **Caparazón Perla** para Plasma 6, los temas Plasma `caparazon`/`caparazon-light`/`caparazon-perla`, las decoraciones Aurorae `Caparazón`/`CaparazónLight`/`CaparazónPerla` y los esquemas `Caparazón*.colors`. Los temas Plasma y Aurorae se materializan en la instalación desde los recursos completos de **Colloid KDE** (GPL-3.0, en `integration/kde/upstream/colloid/`): variante sólida sin blur, metadatos Plasma 6, nombres Caparazón y recolor con la paleta Material 3 activa. `caparazon-kde-theme` (backend Go) los instala en `$XDG_DATA_HOME`, sincroniza `Caparazón.colors`, los SVG de `caparazon`/`Caparazón` y el tema de apps con la paleta activa de la shell, y puede aplicar el tema sin `sudo`; `install.sh` compila el backend y lo ejecuta con `--install --sync --no-apply`. Documentación: [`docs/kde-theme.md`](docs/kde-theme.md).

## Componentes

### `StyledSurface`

Archivo: `components/StyledSurface.qml`.

- Propiedades: `variant` (`bg`/`popup`/`bar`/`dock`/`rail`/`card`/`chip`/
  `pane`/`common`), `radius` (`-1` usa `Theme.radius` o el del perfil),
  `color` opcional, `showBorder`, `profileId` para vistas previas.
- Dibuja con `Canvas` la superficie resuelta de `Theme.surfaces[variant]`
  (sólido, degradado lineal/radial multitono o halftone) con recorte por radio
  o chaflán a 45° y borde; la opacidad se aplica sólo al fondo.
- Los hijos entran por la propiedad por defecto. No usa `QtQuick.Controls` ni
  colores hardcodeados.

### `ConfigCard`

- Raíz `Item` sin relleno propio; el fondo es un `StyledSurface` con
  `variant: "card"` y `radius: Theme.radiusCard`.
- Cabecera con badge (`ConfigIcon` basado en `LineIcon` o `glyph` kanji),
  título, subtítulo y acción opcional; el contenido se inyecta en
  `ColumnLayout`.

### `SegmentedChoice`

Archivo: `modules/secondmenu/SegmentedChoice.qml`.

- Fila de segmentos con `options: [{ key, label }]`, `value` y señal `picked(key)`.
- Activo: fondo `m3Primary`, texto `m3OnPrimary`. Inactivo: `Theme.chip`, texto `Theme.text`.
- Transición de color con `Theme.durFast`.
- No recorta etiquetas: usar textos cortos. Para catálogos más grandes, usar `Grid` + `Repeater` de chips.

### Chips de lista

- `Rectangle` con `radius: Theme.radius`, `height: 28`, fondo `Theme.chip`.
- Activo: `m3SurfaceContainerHighest`, borde `m3Primary` de 2 px, texto `Font.DemiBold`.
- Interacción: `MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor }`.

### `DropdownChoice`

Archivo: `modules/secondmenu/DropdownChoice.qml`.

- Desplegable compacto sin `QtQuick.Controls`: cabecera de 30 px (26 px con
  `compact: true`) con valor actual sobre `Theme.chipHover` y borde
  `Theme.m3OutlineVariant` (o `m3Primary` abierto), y lista flotante
  superpuesta que se cierra al elegir o al pulsar de nuevo la cabecera. No
  empuja el resto de la tarjeta ni crea scroll interno.
- La lista sigue el mismo lenguaje que el `FloatingMenu` de Configs rápidas:
  relleno `Theme.chip`, borde `Theme.m3Outline`, radio `Theme.radius + 4`,
  margen interior de 8 px y entrada animada con `Theme.dur` (opacidad,
  `scale` 0.96→1 y desplazamiento de -5 px, o +5 px con `opensUpward: true`
  para los selectores de la fila inferior). El panel que la contiene sube de
  capa (`z`) mientras está abierta para no quedar tapado por la tarjeta vecina.
- Las opciones pueden llevar `swatch` (`#rrggbb`): se pinta una muestra de
  color junto al texto, tanto en la cabecera como en cada fila.
- Muestra como mucho 6 filas centradas en el valor actual; si hay más
  opciones (resoluciones), se navega con la rueda o con las flechas ▴/▾ de los
  extremos.
- Activo: cabecera `Theme.chipHover` con borde `m3Primary`; opción actual con
  fondo `m3Primary` y texto `m3OnPrimary`.

### `SettingSwitch`

Archivo: `modules/secondmenu/SettingSwitch.qml`.

- Fila de 46 px con etiqueta, nota opcional y muestra de color opcional junto
  al asa; `compact: true` la reduce a 30 px con nota (24 px sin ella) para las
  tarjetas 2×2 de Niri.
- Relleno `Theme.chipHover` (nunca negro puro). Interruptor de 38×22 px
  (34×20 en compacto): pista `m3Primary` cuando está activo y `Theme.chip`
  con borde `m3OutlineVariant` cuando no; asa de 14 px con
  `m3OnPrimary`/`textDim`.
- Uso: ajustes booleanos de Ventanas y Comportamiento (en Comportamiento dos
  filas fijas con aire debajo) y el interruptor de monitor principal en
  Monitores; en Ventanas la muestra de color va a la izquierda del asa.

### `SettingSlider`

Archivo: `modules/secondmenu/SettingSlider.qml`.

- Deslizador sin controles de Qt: etiqueta, valor con sufijo y pista de 8 px
  con relleno `m3Primary`; `compact: true` reduce la fila a 23 px, deja
  etiqueta, pista y valor en una sola línea sobre la tarjeta (sin caja) y usa
  pista de 4 px con asa de 12 px `Theme.chip` y borde `m3Outline`.
- La variante no compacta mantiene fondo `Theme.chipHover`. Nunca usa
  superficies negras puras.
- Mientras se arrastra emite `moved(value)` para actualizar la vista previa;
  al soltar emite `committed(value)` una sola vez para llamar al CLI.

### `StepperInput`

Archivo: `modules/secondmenu/StepperInput.qml`.

- Entrada numérica de 30 px (24 px en compacto) sobre `Theme.chipHover` con
  borde `Theme.m3OutlineVariant`, flechas arriba/abajo y confirmación con
  Intro o al perder el foco; emite `valueEdited(value)` sin escribir por su
  cuenta. En compacto oculta la etiqueta y centra el número.

### Botón de acción

- `Rectangle` de 34 px, radio `Theme.radius`, fondo `m3Primary`, texto `m3OnPrimary` 12 px `DemiBold`.
- Deshabilitado o en curso: `Theme.chip` con `Theme.text`.
-Texto: verbos cortos en español (`Aplicar`, `Aplicando…`).

### Hosts de panel

- `Item` con `width: parent.width` y `height: loader.item ? loader.item.implicitHeight : 0`.
- `Loader { anchors.fill: parent; sourceComponent: ... }`.
- Nunca alturas fijas como `360` ni `Math.max(280, ...)` para contenido.

## Layout del submenú

- Raíz: `Flickable` con `clip: true`, `contentWidth: width`, `contentHeight: body.implicitHeight`, `boundsBehavior: Flickable.StopAtBounds` e `interactive: contentHeight > height`.
- `Column id: body` con `width: root.width`, `spacing: 10`.
- Cabecera: `Row id: header`, altura 22, texto 15 px `DemiBold`.
- **Niri configs** usa un tablero 2×2 de tarjetas sin cabecera ni pie de categoría: Monitores y Ventanas a la izquierda (columna más ancha, ~66 %) y Teclado y Comportamiento a la derecha (~34 %). El alto de las tarjetas se deriva de todo el alto visible del submenú (`boardHeight`, `topRowHeight`, `bottomRowHeight`), como en Configs de Caparazón Shell, y los controles usan sus variantes compactas para que las cuatro tarjetas entren sin bajar por la categoría en el tamaño normal del submenú (700×514).
- Las listas largas usan `Grid` + `Repeater` sin `GridView` interactivo.

### Configs de Caparazón Shell

- La categoría usa el rail global del menú secundario; no añade otra barra
  lateral dentro del panel.
- La tarjeta **Apariencia** (`AppearancePanel.qml`) es la primera y unifica
  **Forma** (`FormaPanel.qml`), **Estilo visual** y **Paleta** en tres pestañas. Debajo hay un
  tablero de tarjetas: **Barra y dock** y **Batería** en la columna izquierda;
  **Escala**, **Música** y **Shell** en la derecha. Todo comparte el scroll del
  `Flickable` del submenú.
- `ConfigCard` centraliza la cabecera con badge, título y subtítulo opcional
  (las tarjetas de Niri configs no lo usan para no repetir en texto lo que ya
  muestran los controles). Todo el
  color sale de `Theme.qml`; no se conserva la paleta violeta fija de la
  propuesta.
- Las miniaturas de estilo muestran las superficies y el acento reales de
  cada paleta. La pestaña **Estilo visual** pinta vistas previas reales con
  `StyledSurface` y `profileId`; **Paleta** pinta las cinco paletas cacheadas;
  **Forma** aplica los overrides de barra, dock y esquinas en caliente. La
  vista previa de barra y dock usa las posiciones guardadas.
- Los controles nuevos (`CompactToggle`, `PositionPicker` y `ScalePicker`)
  son compactos, pero conservan el contrato funcional del panel anterior.

### Niri configs

- Tablero 2×2 dentro del único `Flickable` de la categoría, sin scrolls
  anidados ni cabecera/pie propios: `MonitorsPanel`, `KeyboardLayoutPanel`,
  `WindowStylePanel` y `WindowBehaviorPanel`, cada uno con raíz `ConfigCard`.
  `boardHeight = Math.max(455, root.height)`; en el submenú de 1920×1080
  (700×514) `contentHeight` coincide con el alto e `interactive` queda en
  falso; si la ventana baja del mínimo, el `Flickable` sigue disponible.
- Columnas asimétricas como en la referencia: izquierda
  `leftColumnWidth = Math.max(260, Math.round((width - 10) * 0.66))`
  (Monitores y Ventanas) y derecha `rightColumnWidth = Math.max(180,
  width - columnGap - leftColumnWidth)` (Teclado y Comportamiento).
- Ningún elemento dentro de las tarjetas usa negro puro: se prefieren
  `Theme.chip`, `Theme.chipHover`, `Theme.m3OutlineVariant` y
  `Qt.darker(Theme.chip, 1.45)` para la vista previa de Monitores.
- Las cuatro tarjetas de Niri configs omiten subtítulos y notas explicativas
  que repetían el estado visible (recuento de monitores, valores de los
  deslizadores, idioma activo, estado de los interruptores o “sigue al
  ratón”): sólo quedan título, controles y mensajes de estado transitorios.
- Las tarjetas interiores (vista previa de Monitores, miniaturas y ventanas
  de la vista previa de Ventanas) no llevan borde neutro
  `m3OutlineVariant`; sólo conservan el borde de estado (`m3Primary` en la
  miniatura seleccionada y el color de borde efectivo en la ventana activa).
- **Monitores**: píldora numerada en la cabecera; vista previa de 132 px a la
  izquierda sin borde, con miniaturas numeradas, la seleccionada con borde
  `m3Primary` y tinte primario (las demás sin borde) y estrella de principal;
  a la derecha interruptor compacto de monitor principal, resolución en
  desplegable compacto, rotación segmentada compacta y fila final con
  steppers x/y compactos y botón Aplicar. La vista previa absorbe el alto.
- **Teclado**: chips oscuros (`Theme.chipHover`, activo `m3Primary`) en tres
  filas fijas de dos (`quickRows`: Español/Latinoamérica, English (US)/English
  (UK), Français/Deutsch), cada fila centrada con `Layout.alignment:
  Qt.AlignHCenter`; dos espaciadores `Layout.fillHeight` simétricos centran el
  bloque completo (chips, desplegable compacto de variante y botón Aplicar)
  en el alto de la tarjeta; mensaje de estado al pie con `elide:
  Text.ElideRight`.
- **Ventanas**: vista previa de 132 px a la izquierda con degradado
  `m3Primary`→`m3Secondary` (redondeado) y dos ventanas verticales de relleno
  `Theme.chip` (la activa con el color de borde efectivo; la inactiva sin
  borde); a la derecha una
  columna que ocupa todo el alto (`Layout.fillHeight`) y reparte el espacio
  entre los tres `SettingSlider` compactos en una línea (Redondeo, Separación,
  Borde, todos con `Layout.fillHeight`) y la fila “Color del borde” con un
  `DropdownChoice` que abre hacia arriba (`opensUpward: true`) y ofrece
  “Automático” más colores manuales derivados de `Theme.qml` (Acento,
  Secundario, Terciario, Error, Claro) con muestra visual; “Automático” envía
  `borderAuto=true` y un color envía `borderColor=#rrggbb` (y conserva el
  color personalizado si el config ya traía uno). La vista previa refleja el
  color elegido. Se aplica al soltar o elegir.
- **Comportamiento**: dos `SettingSwitch` de 46 px (Enfoque automático y
  Centrar ventanas), sin notas ni relleno sobrante, aplicados al instante.
- `ConfigCard` expone `contentSpacing` (8 px por defecto; 0-6 px en las
  tarjetas densas) y los mensajes de error/aviso van en una línea con
  `elide: Text.ElideRight`. `Theme.qml` expone `m3Secondary` para el
  degradado de la vista previa de Ventanas.
- El CLI expone `window-style` y `window-behavior` (lectura JSON y
  `--set clave=valor`). El snippet `config.d/26-shell-window-style.kdl` se
  incluye después de `25-border-accent.kdl`; con borde automático sólo fija la
  anchura para no pisar el acento. El centrado de ventanas se guarda siempre
  en un layout persistente (`20-layout-and-overview.kdl` o el config raíz),
  nunca en ese snippet generado, para que sobreviva a cambios de borde y
  reinicios; el teclado se escribe en el dueño del bloque `xkb` y se relee al
  arrancar la shell.
- Los tests de contrato de paneles están en `tests/test_niri_configs_panel.py`,
  `test_monitors_panel.py`, `test_keyboard_layout_panel.py`,
  `test_niri_window_panels.py` y `tests/test_niri_window_style_cli.py` (que
  cubre la persistencia entre procesos y la regeneración del snippet del
  acento).

## Interacción y feedback

- Un clic cambia selección pendiente; un botón **Aplicar** confirma los cambios persistentes.
- En Niri configs, Monitores y Teclado llevan botón Aplicar porque modifican el config; los ajustes de Ventanas y Comportamiento se aplican al instante.
- Los mensajes de estado van al final del panel, con error en `m3Error` y aviso en `Theme.textDim`.
- No se anuncian reinicios de shell cuando la acción sólo recarga niri.
- No se agrega sonido, vibración ni animación nueva; si hace falta, usar `Theme.durFast`/`Theme.dur`.

## Límites

- QML puede leer/escribir estado del sistema únicamente mediante `Process { command: ["caparazon-wm", ...] }`.
- Prohibido en QML de paneles: `FileView`, `.config/niri`, `~/.config`, `niri msg`, `localectl`, `kwriteconfig6`.
- La config de niri, KDE y autostart se modifica sólo desde la CLI, con escritura atómica y validación.
- No se toca `40-environment.kdl` ni `~/.config/autostart/caparazon.desktop`.

## Verificación visual

El QA visual lo hace el usuario de forma manual cuando lo pida. No se mueve el mouse ni se capturan pantallas sin permiso explícito.

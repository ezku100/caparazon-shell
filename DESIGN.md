# DESIGN.md — Caparazón Shell

Estado: extraído del código existente el 2026-11-22. Este documento describe el sistema visual ya en uso; no propone un rediseño.

## Principios

- La fuente visual es `theme/Theme.qml`. Los componentes no inventan colores, tamaños ni animaciones nuevas.
- El submenú usa un solo `Flickable`; los paneles hijo crecen por `implicitHeight`. No se anidan scrolls.
- La interacción se construye con `QtQuick` básico: `Rectangle`, `Text`, `MouseArea`, `Grid`, `Column`, `Repeater` y el compartido `SegmentedChoice`. No se usa `QtQuick.Controls`.
- QML nunca escribe ficheros ni llama a `niri`: todo paso al sistema pasa por `caparazon-wm`.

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
- Sin transparencias nuevas; la sombra y el glow viven en `Theme.qml`.

## Tipografía

- Familia: `Theme.fontUI` (`Noto Sans Display`); CJK: `Theme.fontJP`.
- Tamaños en uso: 11 px para ayuda/etiquetas, 13 px para controles y texto de lista, 15 px para cabeceras de categoría, 16 px para títulos de panel.
- Pesos: `Font.DemiBold` para cabeceras, títulos y selección; `Font.Normal` para el resto.
- El texto secundario usa `Theme.textDim` y `wrapMode: Text.WordWrap` cuando puede crecer.

## Forma y espacio

- Radio general: `Theme.radius` (16). Segmentos: radio 12.
- Espaciado típico: 4 px entre listas, 6 px entre chips, 8 px dentro de controles, 10 px entre bloques del `Column` raíz.
- Alturas recurrentes: 22 px cabecera de categoría, 28 px fila de lista/chip/botón pequeño, 34 px botón principal, 44 px `SegmentedChoice`.
- Padding lateral: 8 px dentro de chips; 14 px global (`Theme.padH`) cuando aplique.
- Un separador de 1 px usa `Theme.m3OutlineVariant`.

## Componentes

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
- El contenido es un tablero de tarjetas: apariencia a la izquierda, barra y
  dock debajo, y escala, música y estado de la shell en una columna derecha.
- `ConfigCard` centraliza la cabecera con badge, título y subtítulo opcional
  (las tarjetas de Niri configs no lo usan para no repetir en texto lo que ya
  muestran los controles). Todo el
  color sale de `Theme.qml`; no se conserva la paleta violeta fija de la
  propuesta.
- Las miniaturas de estilo muestran las superficies y el acento reales de
  cada paleta. La vista previa de barra y dock usa las posiciones guardadas.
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

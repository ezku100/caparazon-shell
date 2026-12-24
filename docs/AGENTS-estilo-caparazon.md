# AGENTS — Filosofía de estilo y menús de Caparazón

Guía operativa para agentes que mantengan la interfaz de **Caparazón Shell**.
Caparazón Shell (GPL-3.0): la base visual y la
arquitectura de menús deben seguir siendo reconocibles como Caparazón. Esta
guía no sustituye a [`AGENTS.md`](../AGENTS.md) (reglas del repo e iconos) ni a
[`DESIGN.md`](../DESIGN.md) (sistema visual actual de Caparazón); concreta qué es
la filosofía original, qué añadió Caparazón y cómo convivir con los ejes actuales
sin degradar el aspecto base.

Fuentes analizadas: copia upstream de `ezku100/caparazon-shell` en
`/tmp/opencode/caparazon-upstream` (commit `e7d6020`, 2026-12-24) y el árbol
actual de este repositorio. Los valores citados como «upstream» salen de sus
QML y de sus tests de contrato (`test_menus_no_blur.py`,
`test_menus_animacion.py`, `test_config_panel_design.py`,
`test_quick_settings_qml.py`, `test_category_rail_contrast.py`,
`test_theme_tokens.py`, `test_shell_style.py`, `test_dock_layout.py`,
`test_app_tile_ghost.py`, `test_icon_tint.py`,
`test_music_normal_layout.py`, `test_music_compact.py`,
`test_notification_chip.py`, `test_bar_horizontal_centering.py`,
`test_second_menu_wiring.py`).

---

## 1. Principios no negociables

1. **La fuente visual es el tema.** Todo color, radio, duración, tipografía y
   sombra sale de `theme/Theme.qml` (y de los tokens de perfil de
   `theme/StyleProfiles.js`). Prohibidos los colores hex, `Qt.rgba()` con
   componentes constantes, `color: "black"/"white"` y las opacidades
   inventadas en QML de UI.
2. **Material 3 opaco por defecto.** Las superficies base son sólidas y
   opacas. La jerarquía se construye con **tono** (`surfaceContainer*`), no con
   cristal, degradados ni sombras. Las únicas excepciones expresivas del
   upstream están documentadas en §5 y son deliberadas (fondo ambiental de
   Música, tarjetas tonales translúcidas del héroe de Configs rápidas, blur del
   menú de sesión).
3. **Sin `QtQuick.Controls`.** La interacción se hace con `QtQuick` básico:
   `Rectangle`, `Text`, `Item`, `MouseArea`, `HoverHandler`, `Grid`, `Column`,
   `Row`, `Flickable`, `ListView`, `GridView`, `Repeater`, `Loader`,
   `MultiEffect` y los componentes propios (`SegmentedChoice`,
   `DropdownChoice`, `SettingSwitch`, `SettingSlider`, `StepperInput`,
   `CompactToggle`, `ToggleRow`, `QuickTile`, `QuickMiniTile`, `QuickSlider`,
   `ExpandableBlock`, `ConfigCard`, etc.).
4. **Un solo scroll por panel.** El submenú usa un único `Flickable` con
   `clip: true`, `contentWidth: width`, `contentHeight: body.implicitHeight`,
   `boundsBehavior: Flickable.StopAtBounds` e `interactive: contentHeight > height`.
   Los paneles hijos crecen por `implicitHeight`; prohibido anidar scrolls o
   fijar alturas como `height: 360` / `Math.max(280, ...)` para contenido.
5. **Sin blur de escritorio en AppMenu ni SecondMenu.** `BackgroundEffect`
   solo se permite en `modules/bar/PowerMenu.qml` (scrim de apagado/sesión).
   AppMenu y SecondMenu no llevan `scrim` ni velo oscuro al abrir.
6. **Hover por opacidad, nunca por color hacia `"transparent"`.** En Qt
   `"transparent"` es negro con alfa 0; interpolar el color pasa por tonos
   negros. Se pintan dos capas (fondo activo y fondo hover) y se anima la
   opacidad con `Theme.durFast` (`Easing.OutQuart`). Al perder una selección,
   el apagado es inmediato (`duration: 0` cuando no está activo).
7. **La sombra es una receta, no una decoración.** Solo hay tres recetas
   válidas en la base:
   - tarjeta de menú (AppMenu / SecondMenu): `MultiEffect` con `blurMax: 16`,
     `shadowEnabled: true`, `shadowOpacity: 0.38`, `shadowBlur: 0.5`,
     `shadowScale: 0.97`, desplazamiento vertical `16`, sin animar la sombra;
   - barra/dock: `blurMax: 32`, `shadowColor: Theme.shadowColor`,
     `shadowOpacity: Theme.shadowOpacity` (0.30 en Caparazón), `shadowBlur:
     Theme.shadowBlur` (0.45), `offsetY: 2`;
   - burbujas contextuales de bandeja/dock: `shadowOpacity: 0.20`,
     `shadowBlur: 0.32`, `offsetY: 3`.
   Tarjetas, tiles, filas y controles **no** llevan sombra.
8. **Bordes solo donde separan de verdad.** `ConfigCard`, el raíl y los chips
   se separan por tono, sin borde. La tarjeta de menú lleva contorno de 1 px
   `Theme.m3OutlineVariant`; los flotantes (`FloatingMenu`,
   `DropdownChoice`, `TileMenu`, diálogo de calendario) llevan borde de 1 px
   `Theme.m3Outline`; el foco de búsqueda/desplegable abierto usa 1 px
   `Theme.m3Primary`. Las burbujas de bandeja/dock no llevan borde.
9. **Interacción honesta.** Un clic cambia selección/estado; `Aplicar`
   confirma cambios persistentes; los mensajes de estado van al final del panel
   (`m3Error` para error, `Theme.textDim` para aviso). No se añaden sonidos,
   vibraciones ni animaciones fuera de `Theme.durFast`/`Theme.dur` sin
   justificarlo en un test.
10. **Iconografía.** Se respeta [`AGENTS.md`](../AGENTS.md): los iconos de
    cromo/estado de la shell son SVG lineales-kanji (`LineIcon` + manifiesto
    `LineIcons.js`), con respaldo `IconResolver.firstOf(...)` solo si falta el
    SVG. Los iconos de apps, `.desktop`, bandeja y notificaciones siguen siendo
    iconos de tema/app (`IconResolver.resolved/source/firstOf`). El kanji
    `猫` de Configs de Caparazón y los números kanji de
    escritorios son tipografía de marca, no iconos lineales. Los iconos se
    tiñen con `Theme.iconTint*`, `m3OnPrimary` o
    `Theme.surfaceItemColor("primary")`, nunca con `Theme.text`/`textDim`.

### 1.1 Los tres ejes de Caparazón y la base canónica

Caparazón añadió tres ejes independientes en `theme/ThemeStyle.qml` y
`modules/secondmenu/AppearancePanel.qml`:

| Eje | Archivo / estado | Qué puede cambiar | Qué NO puede cambiar |
|---|---|---|---|
| **Paleta** | `ThemeStyle.style` (`material`, `oled`, `perla`, `ghost`, `mamba-negra`), `ThemeStyle.paletteSource` | Los 17 roles M3 de `MatugenPalette` (`surface*`, `fg*`, `outline*`, `primary`, `error`…) | Forma, perfil visual, opacidad base |
| **Forma** | `ThemeStyle.shapeBar/shapeDock/shapeCorners` + `ThemeStyle.screenCorners` | Geometría de barra (`lip`/`contained`/`pill`), dock (`default`/`floating`/`integrated`), esquinas (`round`/`square`/`cut`) y cuñas de esquina de pantalla (`screenCorners`, activables solo con radio > 0 y sin `cut`) | Colores, superficies, tipografía |
| **Estilo visual** | `ThemeStyle.profile` + `theme/StyleProfiles.js` (12 perfiles) | Superficies (`solid/linear/radial/halftone`), opacidad de fondo, bordes, sombra, tipografía, forma por defecto de barra/dock | La paleta elegida (salvo perfiles con paleta propia declarada), la Forma sobrescrita, los datos/CLI |

**Regla de oro:** el perfil `caparazon` (valor por defecto) es la **base canónica
de Caparazón**. Cualquier diferencia visual entre `profileId == "caparazon"` sin
overrides de Forma y los valores de esta guía es un bug de fidelidad, no una
mejora. Los otros 11 perfiles (`dotsquared`, `frutiger-aero`, `frutiger-aqua`,
`gnome`, `liquid-glass`, `manga`, `retro`, `lithic`, `material`, `adwaita`,
`fluent`) son **estilos opcionales** que pueden usar degradados, halftone,
cristal, cortes a 45° y sombras duras; no deben contaminar la base ni obligar a
los componentes base a depender de `StyledSurface`. Los nombres visibles de
los cuatro lenguajes son **Lithic, Material, Adwaita y Fluent** (sin prefijo
«Ryoku»; `ryoku-lithic`/`ryoku-material`/`ryoku-adwaita`/`ryoku-fluent` solo se
aceptan como alias legacy al leer `style.json` o la CLI).

`components/StyledSurface.qml` es el pincel de los perfiles opcionales y de las
vistas previas. Si se usa en un componente base, el perfil `caparazon` debe
resolver exactamente a los mismos colores, bordes y radios que los tokens
originales (ver §5.2), o debe existir un camino clásico por tokens para
`caparazon` (como ya hacen `Bar.qml` y `Dock.qml` con `classicBar`/`classicDock`).

---

## 2. Tokens, tipografía, forma y movimiento

### 2.1 Color (upstream `theme/Theme.qml` y `MatugenPalette.qml`)

Todos los valores son **100 % opacos**:

| Rol M3 (`Theme.`) | Alias / uso | Uso canónico |
|---|---|---|
| `m3Surface` | — | Superficie más baja de la paleta; los paneles usan `Theme.surface` (`m3SurfaceContainer`) |
| `m3SurfaceContainerLowest/Low` | — | Tonos bajos; no abusar en tarjetas |
| `m3SurfaceContainer` | `Theme.surface` | Relleno de barra, dock, tarjeta de menú, fondo de burbuja de bandeja/dock |
| `m3SurfaceContainerHigh` | `Theme.chip` | Tarjetas (`ConfigCard`), raíl, chips, tiles, búsqueda, pestañas de modo, tarjetas de héroe/calendario/notificaciones, `QuickSlider` |
| `m3SurfaceContainerHighest` | `Theme.chipHover` | Hover de chips/filas, fondo interior de controles sobre tarjeta (`SegmentedChoice` inactivo, `SettingSwitch`, `SettingSlider`, `StepperInput`, cabecera de `DropdownChoice`) |
| `m3OnSurface` | `Theme.text` | Texto principal, títulos, valores |
| `m3OnSurfaceVariant` | `Theme.textDim` | Texto secundario, notas, etiquetas, placeholders |
| `m3Primary` | — | Acento: selección, relleno activo, foco, progreso, iconos activos, reloj (minutos), enlace |
| `m3OnPrimary` | — | Texto/icono sobre `m3Primary` |
| `m3Secondary` | — | Degradado de vista previa de Ventanas en Niri configs |
| `m3Tertiary` | — | Acento terciario (espectro, detalles) |
| `m3Outline` | — | Borde 1 px de flotantes (`FloatingMenu`, lista de `DropdownChoice`) y del menú contextual de tile |
| `m3OutlineVariant` | `Theme.hairline` | Contorno de tarjeta de menú, separadores de 1 px, pistas de sliders, bordes de foco de campos |
| `m3Error` | — | Error, batería crítica, acción destructiva |
| `m3ErrorContainer` / `m3OnErrorContainer` | — | Estado de grabación / avisos de error |

Atajos de tinte de iconos (upstream y Caparazón): `lightSurface` se detecta por
luminancia de `m3SurfaceContainer`; en superficie clara `iconTint` es
`m3Primary` lavado con la superficie (`iconTintWash = 0.30`,
`iconTintHover` con `0.50`) y `iconTintMuted = iconTint`; en oscura
`iconTint = m3OnSurface`, `iconTintMuted = m3OnSurfaceVariant`,
`iconTintHover = m3OnSurface`. No se usan `text`/`textDim` para teñir iconos.

> **Excepción de Estado (upstream):** el dock usa `m3Primary` para apps con
> ventana abierta (en claro usa `iconTint`); `PowerMenu` usa `m3Primary` en
> hover y `iconTintMuted` en reposo; `RailButton` conserva `iconTintMuted`
> también en selección y solo cambia el fondo a `m3Primary`. Esta última regla
> está fijada por `test_category_rail_contrast.py` del upstream.

### 2.2 Métricas base

| Token / valor | Upstream | Notas Caparazón |
|---|---|---|
| `barHeight: 40` | barra visible | igual |
| `dockHeight: 52` | dock visible | igual |
| `dockHotEdge` / `barHotEdge: 6` | franja sensible | Caparazón usa `16` por soporte táctil (compatible; no cambia el dibujo) |
| `radius: 16` | radio general de tarjetas/controles | Caparazón lo deriva de `Theme.roundness` (16 en `caparazon`) |
| `radiusTop: 18` | radio cóncavo del labio de barra/dock | Caparazón `roundness + 2` (18 en `caparazon`) |
| `padH: 14` | padding lateral | igual |
| `barWidthFrac: 0.88` | barra flotante al 88 % del monitor | igual en las 3 formas visibles; 1.0 en Modo Marea. La ventana de barra cubre todo el monitor y la superficie visible se centra con `sideMargin = round(W·(1-frac)/2)` |
| `shapeEdgeInset` / `compactEdgePadding` | no existe en upstream | insets de forma Caparazón: `lip` 0; `contained`/`pill` 4 px al filo (`shapeEdgeInset`, con `min(barFrameBorderWidth,4)` si hay marco fino) y padding compacto de 8 px en los extremos del carril (`compactEdgePadding`) en lugar de `radiusTop + padH`; `shapeSideInset` es 0 |
| `shadowPad: 12` | aire de ventana para la sombra | igual; aire de sombra de barra/dock, nunca margen de contenido en `contained`/`pill` |
| `dockColumn` / `dockRow` spacing `6` | separación de iconos del dock | igual |
| `AppMenu card`: ancho `min(860, max(640, 60 % pantalla))`, alto `min(620, max(460, 62 %))` | 860×620 máx. | Caparazón lo conserva |
| `SecondMenu card`: ancho `min(800, max(620, 55 %))`, alto `min(550, max(430, 70 %))` | 800×550 máx. | Caparazón lo conserva (`* 0.70` probado) |
| Raíl: `railWidth: 60`, `railInset: 8` | barra lateral de 44 px visibles, radio 18, sin borde | igual en base |
| `contentArea`: márgenes `izq 20 + railInset`, `der 20`, `arriba/abajo 18` | área de panel | igual |
| `QuickSettings content`: alto mínimo `440`; héroe ancho `max(256, min(300, 37 % del contenido))`; `RowLayout spacing 12` | panel de Configs rápidas | igual |
| `MetricsColumn` (Monitor del sistema): `max(168, min(200, 27 %))`, spacing `7` | columna de métricas | igual |
| `Calendar`: `Row spacing 12`, tarjeta calendario `radius 16`, columna derecha `max(220, min(280, ...))` | mes + notificaciones | igual |

### 2.3 Tipografía

- Familias: `Theme.fontUI` = **`Noto Sans Display`**; `Theme.fontJP` =
  **`Noto Sans CJK JP`**; `Theme.fontSerif` = **`Noto Serif`** (título del
  álbum en Música) ; emojis con **`Noto Color Emoji`**; despedida de
  `PowerMenu` con **`Noto Serif CJK JP`**. Caparazón permite que el perfil active
  otra familia (`StyleProfiles.js`), pero `caparazon` debe mantener estas cuatro.
- Tamaños y pesos canónicos:
  - **10 px**: notas de ayuda, pestañas de modo compactas, subtítulos
    diminutos, etiquetas de sección (`DemiBold`/`Medium`), teclas de atajo;
  - **11 px**: etiquetas, ayudas, cabeceras de sección, subtítulos de ConfigCard
    y de tiles, cabecera de tarjeta de notificación, etiqueta de `QuickTile`;
  - **12 px**: controles, filas de lista, botones de píldora, títulos de tile,
    cabeceras de submenú pequeño, textos de formulario;
  - **13 px**: texto de lista/control general, título de notificación, etiqueta
    de `SettingSwitch` no compacto, etiqueta de `SegmentedChoice` no compacto;
  - **14 px**: título de `ConfigCard` (`DemiBold`), versión de texto destacada;
  - **15 px**: cabecera de categoría (`DemiBold`), nombre en Configs rápidas;
  - **16–17 px**: títulos de panel/día del calendario, badge kanji del raíl;
  - **19–20 px**: nombre de usuario en Configs rápidas y título de detalle de
    app (`Bold`); reloj del héroe **56 px `Font.Black`**;
  - **46 px `DemiBold`**: reloj de la tarjeta Calendario.
- Pesos: `Font.Normal` para texto corrido; `Font.Medium` para nombres de app,
  entradas de búsqueda y filas; `Font.DemiBold` para cabeceras, títulos,
  etiquetas de control, valores y selección; `Font.Bold` para títulos de
  detalle y énfasis; `Font.Black` solo en el reloj grande.
- `Theme.text` para títulos/valores, `Theme.textDim` para ayudas/notas;
  `elide: Text.ElideRight`/`maximumLineCount` en textos que puedan crecer;
  `wrapMode: Text.WordWrap` solo en textos explicativos.

### 2.4 Forma, radio, espaciado y alturas

| Elemento | Valor canónico upstream |
|---|---|
| Tarjeta de menú (App / Second) | radio **24**, superficie `Theme.surface`, contorno 1 px `m3OutlineVariant`, sombra §1.7 |
| Raíl lateral | radio **18**, `Theme.chip`, **sin borde**, padding superior `12`, `spacing: 3` |
| `ConfigCard` | radio **16** (`Theme.radius`), `Theme.chip`, **sin borde ni sombra**; padding lateral `16`, cabecera `top 14`, hueco cabecera-contenido `8`, fondo `14`, `contentSpacing: 8` |
| `ConfigIcon` badge | 34×34, radio **11**, `m3Primary`, icono 18 px `m3OnPrimary`; glifo kanji 17 px `fontJP DemiBold` |
| Búsqueda de AppMenu | alto **46**, radio `height/2` (23), `Theme.chip`; foco 1 px `m3Primary` |
| Pestañas de modo | contenedor alto **46**, radio 23, `Theme.chip`; pestaña **38** alto, radio 19; icono 14, texto 12 `DemiBold`; activo `m3Primary`/`m3OnPrimary`, inactivo hover `Theme.chipHover` |
| Chips de alcance (spotlight) | alto **26**, radio 13, texto 11 `DemiBold`; activo `m3Primary` |
| Fila de lista (`appList`) | alto **52**, radio 12; selección/hover `Theme.chipHover`; icono 30; nombre 12 `DemiBold`; categoría 10 |
| Tile de app (`AppTile`) | 106×108; pill de hover inset 4, radio 16, `Theme.chipHover`; icono 42 en caja 54 (`topMargin 12`); etiqueta 12 `Medium` (`text` activo, `textDim` normal) |
| Panel de detalle AppMenu | radio **18**, `Theme.chip`; `Flickable` con márgenes 20; icono 68 en caja 68 radio 18 `Theme.surface`, icono 50; título 20 `Bold`; subtítulo 11 `textDim`; `PillButton` alto 34 radio 17; filas de acción 42 radio 12 hover `chipHover` |
| Emojis | celdas 52 px de alto, radio 12, hover `chipHover` animado por opacidad `durFast`; glifo 26 px |
| Portapapeles | cabecera 28 px; filas 140 px radio 12 hover `chipHover`; miniatura 64×64 lateral izquierda; texto 11 `PlainText`; hora 10 `textDim` |
| Menú contextual de tile | ancho **244**, radio `Theme.radius + 4` (20), `Theme.chip`, borde 1 `m3Outline`, padding 8, filas 32 px radio 16/`Theme.radius`, hover `chipHover`, icono 16, texto 12 `Medium`; máx. alto 352 |
| `FloatingMenu` (Configs rápidas) | radio `Theme.radius + 4` (20), `Theme.chip`, borde 1 `m3Outline`, padding 8, offset 6 px; `z: 30` |
| `DropdownChoice` | cabecera 30 (compacta 26), radio 10/8, `internalbg` (`chipHover` en `caparazon`), borde 1 `m3OutlineVariant` (abierta `m3Primary`); lista radio 20, `popup`, borde 1 `m3Outline`, filas 28 (compacta 24), máximo 6 visibles, padding 8 |
| `SegmentedChoice` | alto 44 (compacto 24); segmento radio 12 (compacto 9), `spacing 4` (compacto 5); activo `m3Primary`/`m3OnPrimary`; inactivo `internalbg` (`surfaceContainerHighest` = `chipHover` en `caparazon`)/`text`, 13 px `DemiBold` (compacto 10) |
| `SettingSwitch` | fila 46 (compacta 30 con nota / 24 sin nota), radio 11/8, `chipHover`; pista 38×22 (compacta 34×20), `m3Primary` activo / `Theme.chip` inactivo; asa 14 px; muestra de color 24/18 radio 7/5 |
| `SettingSlider` | fila 34 (compacta 23), radio 10 solo en no compacta (`chipHover`); pista 6 (compacta 4) `m3OutlineVariant` con relleno `m3Primary`; asa 14 (compacta 12) `m3Primary` con borde 2 `Theme.chip`; etiqueta 72 (compacta 60), 12/11 `DemiBold` |
| `StepperInput` | 108×30 (compacto 48×24), radio 10/8, `chipHover`; flechas `▴/▾` 8/7 px `textDim`; texto 11/10 |
| `CompactToggle` | alto 28, radio 12, `Theme.chip`; pista 30×18 radio 10 (`m3Primary`/`chipHover`), asa 12; etiqueta 10 `DemiBold` |
| `ToggleRow` | alto 54, radio 14, `Theme.chip`; etiqueta 14 `DemiBold`, nota 11 `textDim`; pista 40×22 radio 11, asa 16 |
| `QuickSlider` | alto 62, radio `Theme.radius` (16), `Theme.chip`; icono 16 a la izquierda (`leftMargin 12`, `topMargin 11`), pista 12 px radio 6 `Theme.hairline`, relleno `m3Primary`, exceso `Qt.darker(m3Primary, 1.6)`, asa 16 radio 8 `m3Primary` con borde 2 `Theme.surface` |
| `QuickTile` | alto 56, radio `Theme.radius`, `chip` normal / `chipHover` hover / `m3Primary` activo; icono 18 (`leftMargin 12`), título 12 `DemiBold`, subtítulo 10; chevron 14 |
| `QuickMiniTile` | 128×56 implícito (la rejilla lo estira), radio `Theme.radius`, icono 18, título 11 `DemiBold`, estado 9; contenido centrado verticalmente; hover `chipHover` |
| `ExpandableBlock` | alto `holder.implicitHeight * progress`, opacidad `progress`, `clip: true`, `Theme.durFast` `OutQuart`, sin desplazamiento vertical |
| `PillButton` | alto 34, radio `height/2`, padding lateral 14 total (`+28`), icono 15, texto 12 `DemiBold`; primario `m3Primary`/`m3OnPrimary`, secundario `Theme.chip`/`Theme.text`; disabled `opacity: 0.45` |
| Botón principal de panel | alto 34, radio `Theme.radius`, `m3Primary`, texto `m3OnPrimary` 12 `DemiBold`; deshabilitado `Theme.chip`/`Theme.text` |
| `PositionPicker` | alto 30, radio 10, `spacing 4`; activo `m3Primary`/`m3OnPrimary`, inactivo `Theme.chip`/`Theme.text`; 4 flechas 16 px `DemiBold` |
| `ScalePicker` | alto 52; pista 6 `Theme.chipHover` con relleno `m3Primary`; asa 18 radio 9 `m3OnPrimary` con borde 3 `m3Primary`; etiquetas 9 |
| `NotificationHistory` | tarjeta radio 16, `Theme.chip`, márgenes 14; cabecera 22; botón de volumen 22×22 radio 11; acciones inferiores 34 px radio 12; filas 60 px radio 12; icono 38×38 radio 10 `Qt.alpha(m3Primary, 0.24)`; texto 11/9; badges de conteo 22×22 radio 11 |
| `CalendarPanel` | layout `Row spacing 12`; tarjeta mes radio 16 `Theme.chip`, márgenes 16/14, `spacing 8`; cabecera mes 30; badge G 24 radio 12; días radio 10, hoy con borde `m3Primary`, seleccionado `m3Primary`/`m3OnPrimary`; columna derecha 220–280; reloj 46 `DemiBold`; píldora clima 30 alto radio 15 `m3Primary` |
| `MusicPanel` | tarjeta de controles 72 alto radio 24 `Qt.alpha(Theme.chip, 0.72)`; botones de control en fila; letra sin tarjeta (13 `Normal` `textDim` / 20 `Bold` `Theme.text`); título del álbum 18 `Noto Serif` |
| `PowerMenu` | iconos de sesión 150 px (mín. 64 por test), hit 128×128, `Row spacing 36`; sin círculo de fondo ni etiquetas; scrim suave `opacity 0.32` sobre escritorio desenfocado; despedida serif CJK JP 44–78 px |
| `Dock` | alto 52; `DockApp` 44×44 (icono 24 upstream; Caparazón 29 px con `Image` 128 px y `MultiEffect`); `MusicWidget` 256×42 radio 12 `Theme.chip`; punto de app abierta 4 px; contador 17 radio círculo `m3Primary` borde 2 `Theme.surface`, texto 9 `Bold` `m3OnPrimary` |

Regla de alturas: los hosts de panel son `Item` con
`width: parent.width` y `height: loader.item ? loader.item.implicitHeight : 0`
(y `Loader { anchors.fill: parent }`); nunca alturas fijas para contenido.

### 2.5 Movimiento

Las curvas replican el lenguaje de **AmBXST** (`tests/test_animation_curves.py`):

- **`OutQuart`** es la curva estándar para opacidad, color, hover, tamaño,
  posición, listas, controles, sliders, menús y cierres.
- **`OutBack`** se conserva para pops/escala de apertura (con
  `easing.overshoot` 1.02–1.2 según el caso).
- **`OutCubic`** queda reservado al deslizamiento de barra y dock (como
  `BarContent`/`DockContent` de AmBXST) para no cambiar su sensación física.
- **`InOutSine`** se usa en bucles ambientales/Ken Burns y **`OutQuad`/
  `InOutQuad`** en oscilaciones cortas (wobble de iconos, campanas).
- No se usan `InCubic` ni `OutQuint` en la UI normal.

| Uso | Valor |
|---|---|
| `Theme.durFast` | **130 ms**, `Easing.OutQuart` (hover, toggles, aparición de chips, color de controles) |
| `Theme.dur` | **220 ms**, `Easing.OutQuart` (flotantes, dropdown, subida de bloques, pliegues) |
| `animOpen` / `animClose` (los 3 menús) | **260 ms / 170 ms**; `closeTimer.interval = animClose + 20` |
| Apertura y cierre de tarjeta de menú | AppMenu (lanzador) y SecondMenu: sólo fundido de entrada y salida (`opacity: 0 ↔ 1` con `duration 200` al abrir y `animClose` al cerrar, `OutQuart`), manteniendo la ventana con `closing` + `closeTimer` (`animClose + 20 ms`), sin `Translate` vertical ni escala. PowerMenu: fundido + desenfoque progresivo (`MultiEffect blur`, `entryBlur 1→0`) y salida en fundido con la ventana retenida por `closing`, sin desplazamiento vertical |
| Tiles de AppMenu | ola de fundido `PauseAnimation { duration: root.active ? Math.min(index * 10, 150) : 0 }` + opacidad con `animOpen`/`animClose` (`OutQuart`); sin escala ni `y` |
| Raíl de SecondMenu | cascada de `index * 45 ms` por botón (`PauseAnimation`); apertura/cierre en opacidad `OutQuart` |
| Panel de SecondMenu | sólo opacidad con `animOpen`/`animClose` (`OutQuart`), sin `y` ni escala |
| `FloatingMenu` / `DropdownChoice` / menú contextual de tile | sólo fundido de opacidad 220 ms `OutQuart`, `visible: opacity > 0`; sin escala ni deslizamiento vertical |
| `ExpandableBlock` | `progress` con `durFast`, altura y opacidad ligadas al mismo progreso; sin desplazamiento vertical |
| `NotificationChip` / `MediaChip` | `presence`: abrir 280 ms / cerrar 150 ms `OutQuart`; sólo fundido en su posición, sin escala ni deslizamiento; `width` con `Theme.dur`; `slot` 260 ms |
| Tarjetas de la barra | `BarPopup`, globos de ayuda de `ResourceRing`/`BatteryIndicator`/`Clock` y tarjeta de opciones de `Clock` aparecen y se despiden con fundido (`Theme.dur` `OutQuart`) en su posición; `closing` (BarPopup) y `optionsClosing` (opciones de captura) mantienen la ventana mapeada `Theme.dur + 20 ms` mientras baja la opacidad; los globos conservan su ancla hasta terminar el fade. El reloj, la píldora de captura/aviso y los chips del héroe de Configs rápidas se funden sin escala ni `Translate` |
| Menús de bandeja y dock | `TrayMenu` (raíz y submenús) y `DockMenu` abren y cierran con opacidad `Theme.dur` `OutQuart`; `closing` + `closeTimer` (`Theme.dur + 20 ms`) mantienen la superficie mapeada hasta terminar el desvanecimiento de salida |
| `CalendarLinkDialog` | velo y tarjeta con fundido `Theme.dur` `OutQuart`, sin desplazamiento ni escala |
| `PowerMenu` | scrim suave `0.32` sobre escritorio desenfocado (`BackgroundEffect.blurRegion` a pantalla completa); apertura 260 ms en fundido + blur (sin `Translate` de entrada); acciones 150 px, hover `scale 1.10`, press `0.90`, elevación `-3`; spring `spring: 4.2`, `damping: 0.42`, `mass: 1`, `epsilon: 0.005`; despedida en fundido (`420 ms OutQuart`) sin escala ni `Translate`, tipeo 70 ms, retención 900 ms |
| Tema automático | revisión cada `30000` ms; mañana Perla (6–12), tarde Material (12–19), noche OLED (19–6) |
| Barra/dock | deslizamiento de revelado/ocultado y frame con `OutCubic` (AmBXST); rebote de ancho y `MusicWidget` con sus duraciones actuales |

La aparición de menús/overlays es sólo fundido también a nivel compositor:
las superficies layer-shell usan `WlrLayershell.namespace: "utility"`, nunca
`notification`, porque KWin 6.7 trae `slidingnotifications` activo por
defecto y desliza las ventanas `Notification`/`CriticalNotification` con un
muelle desde el borde (eso producía el movimiento de abajo hacia arriba aun
con el QML sin `Translate`). `utility` queda fuera del `WindowHeap` de
Overview (máscara 0) y no lo capturan `slidingnotifications` ni
`fadingpopups`.

Regla: `Theme.durFast`/`Theme.dur` son los únicos tiempos permitidos para
microinteracciones; las duraciones de apertura/cierre de menú son contrato de
`test_menus_animacion.py`.

---

## 3. Patrones exactos de los menús originales

### 3.1 AppMenu (`modules/appmenu/AppMenu.qml`)

**Cromo y geometría**

- `PanelWindow` overlay a pantalla completa, `color: "transparent"`, `aboveWindows: true`,
  scope layer-shell `utility` (fuera de Overview y sin `slidingnotifications`),
  foco de teclado exclusivo cuando está activo; **sin** `scrim` ni
  `BackgroundEffect`.
- Tarjeta centrada: ancho `min(860, max(640, round(screen.width * 0.60)))`,
  alto `min(620, max(460, round(screen.height * 0.62)))`.
- Fondo `cardSurface`: `Theme.surface`, radio **24**, borde 1
  `m3OutlineVariant`; se dibuja mediante `MultiEffect.cardFx` (sombra §1.7) y
  `visible: false` en la fuente.
- Raíl: `x/y = railInset (8)`, ancho `railWidth - 2*railInset` (44), alto
  `parent.height - 16`, radio **18**, `Theme.chip`, sin borde; columna
  `topMargin 12`, `spacing 3`; botones `RailButton` 36×32 radio 11 (selección
  `m3Primary`, hover `chipHover`, icono 18 px; icono seleccionado conserva
  tinte apagado en upstream, solo la píldora es acento).
- Área de contenido: `left: rail.right + 20 + railInset`, márgenes derecho 20,
  arriba/abajo 18. `appsAreaWidth = contentWidth - 22`; columnas de app
  `max(3, floor(appsAreaWidth / 142))`; celda `appCellHeight: 108`; emojis
  `max(4, floor(contentWidth / 54))`, celda 52.

**Búsqueda y cabecera**

- `searchBox` alto **46**, radio `height/2`, `Theme.chip`; foco 1 px
  `m3Primary`; icono de lupa 18 px a `x: 18`; `TextInput` 14 `Medium`, texto
  `Theme.text`, placeholder `textDim`, selección `m3Primary`/`m3OnPrimary`;
  badge `Esc` 30×22 radio 6 `Theme.surface` texto 10; botón limpiar 26×26
  circular `chipHover` al hover con `×` 18 px.
- Botón cambiar vista (cuadrícula/lista) 38×38 circular `Theme.chip`,
  hover `Theme.chipHover`, icono 17.
- `modeTabsBox`: alto 46, radio 23, `Theme.chip`, padding 4; pestañas
  Apps/Emojis/Portapapeles de 38 px de alto y radio 19, `spacing 2`; activa
  fondo `m3Primary`, icono/texto `m3OnPrimary`; inactiva hover `chipHover`;
  texto 12 `DemiBold`, icono 14.
- `scopeBar` (búsqueda spotlight): aparece debajo con `topMargin 12`, alto 26;
  chips de 26 px radio 13, texto 11 `DemiBold`; activo `m3Primary`; hover
  `chipHover`.
- Al escribir en Apps se activa el modo spotlight (secciones `MEJOR RESULTADO`,
  `APLICACIONES`, `EMOJIS`, `PORTAPAPELES`, `ARCHIVOS`, `ACCIONES`; fila mejor
  resultado 64 px radio 14 `m3Primary`/`m3OnPrimary`, resto 48 px radio 14
  hover/selected `chipHover`; cabecera de sección 26 px, texto 10
  `DemiBold`, `letterSpacing 0.6`, `textDim`; fila de pistas al pie 22 px con
  teclas en chips 20×18 radio 5 `Theme.chip`).

**Cuerpo**

- Vista **cuadrícula**: cabecera con "Recientes" (hasta 5) y "Todas las
  aplicaciones" en `textDim` 11 `DemiBold` con icono 13; `GridView` con
  `cellWidth/cellHeight` calculados, `clip: true`,
  `boundsBehavior: Flickable.StopAtBounds`, `keyNavigationWraps: true`;
  `AppTile` 106×108 con pill de hover radio 16, icono 42, etiqueta 12
  `Medium`; tambaleo de rotación al seleccionar (`90/95/85/75/85 ms` y pausa
  240 ms; reset a `duration: 0`); índice alfabético lateral 18 px de ancho,
  botón 18×16 radio 8, letra 9 `DemiBold`; ola de entrada de tiles §2.5.
- Vista **lista**: `ListView` de ancho `min(244, 36 %)`, `spacing 4`; fila 52
  px radio 12, activa/hover `chipHover`, icono 30, nombre 12 `DemiBold`
  (`text` si seleccionada, `textDim` si no), categoría 10 `textDim`.
  Panel de detalle a la derecha: radio 18 `Theme.chip`, `Flickable` con
  márgenes 20; cabecera icono 68 en caja radio 18 `Theme.surface`, título 20
  `Bold`, subtítulo 11 `textDim`; `PillButton` (Abrir primario, Anclar,
  Ubicación); título "Acciones rápidas" 11 `DemiBold` `textDim`; filas 42
  radio 12 hover `chipHover`; resumen de uso 10 `textDim`.
- **Emojis**: `GridView`, celda 52 px de alto, tile inset 3 radio 12
  `chipHover` con opacidad animada `durFast` (no color→transparent),
  `Noto Color Emoji` 26.
- **Portapapeles**: cabecera 28 ("Portapapeles" 13 `DemiBold`, botón
  "Limpiar" 54×26 radio 13, hover `chipHover` y texto `m3Primary`); `ListView`
  `spacing 4`; filas 140 px, hover radio 12 `chipHover`, contenido **fuera**
  del rectángulo de hover; imagen 64×64 a la izquierda si la entrada es una
  imagen; texto con `textFormat: Text.PlainText` (nunca rich text), preview 11
  y hora 10 `textDim`; estado vacío centrado 13 `textDim`.
- **Menú contextual de tile** (clic derecho): burbuja `TileMenuRow` de 32 px,
  radio `Theme.radius`; cabecera con icono 44 en caja radio 12
  `Theme.surface`, nombre 13 `DemiBold`, subtítulo 10 `textDim`; acciones
  Abrir/Anclar/Ubicación/Ocultar + acciones `.desktop`; se cierra con clic
  fuera (`MouseArea z:40` que se traga el clic).

**Interacción**

- `Esc` cierra; `Ctrl+H` muestra/oculta apps ocultas (atenuadas al final);
  flechas/`Enter` navegan sin quitar foco al buscador; el último dispositivo
  usado (teclado/ratón) manda (`InputMode.js`); hover no roba selección al
  teclado salvo movimiento real del puntero.
- Clic derecho en tile abre el menú contextual; clic normal lanza la app vía
  `openapp.sh` fuera del cgroup; las apps ocultas visibles se atenúan con
  `opacity: 0.45` y no cambian el layout.

### 3.2 SecondMenu (`modules/secondmenu/SecondMenu.qml`)

**Cromo**

- Igual que AppMenu en overlay, sin scrim ni blur; tarjeta centrada con ancho
  `min(800, max(620, round(55 %)))`, alto `min(550, max(430, round(70 %)))`,
  radio **24**, `Theme.surface`, borde 1 `m3OutlineVariant`, sombra §1.7.
- Raíl idéntico al de AppMenu (44×alto, radio 18, `Theme.chip`, sin borde,
  `spacing 3`), botones `RailButton` con cascada de 45 ms al abrir.
- `contentArea` con los mismos márgenes que AppMenu. El `Loader` del panel
  hace sólo fundido con `animOpen`/`animClose`, sin desplazarse desde abajo.
- Categorías base upstream (orden): `rapidas` ("Configs rápidas"), `calendario`
  ("Calendario"), `musica` ("Música"), `diseno` ("Diseño"), `sistema`
  ("Monitor del sistema"), `configs` (glifo `猫`, "Configs de Caparazón
  Shell"); `niri-configs` solo si `CompositorService.niri`. **Caparazón** añade
  `barra-dock` y sustituye `diseno` por `fondos` (`WallpaperPanel`), y usa el
  glifo `猫` con la etiqueta `Configs de Caparazón Shell`; son cambios
  funcionales/de marca aceptados, pero no deben introducir un lenguaje visual
  distinto.

**Configs de Caparazón (upstream `ShellConfigPanel.qml`)**

- Vive dentro del rail global, sin barra lateral propia ni `FloatingWindow`.
- `Flickable` raíz + `Column id: body` con `spacing: 0`; tablero con
  `columnGap: 12`, `dashboardGap: 8`; columna derecha
  `max(210, min(270, 38 %))`, izquierda el resto.
- Alturas derivadas del alto visible: Apariencia `max(188, 42 %)`, Barra y
  dock `max(190, resto)`, Escala `max(138, 33 %)`, Música `max(134, 32 %)`,
  Shell `max(148, resto)`.
- `ConfigCard`: raíz `Rectangle` radio 16 `Theme.chip`; cabecera con badge
  34×34 radio 11 `m3Primary` + icono 18 `m3OnPrimary` (en Caparazón `ConfigIcon`
  usa `LineIcon`), título 14 `DemiBold`, subtítulo 11 `textDim`, acción
  opcional a la derecha; contenido en `ColumnLayout` con márgenes 16,
  `topMargin 8`, `bottomMargin 14`, `spacing 8`.
- Tarjeta Apariencia: selector segmentado Automático/Manual; rejilla de 5
  tarjetas de paleta (106 px alto, radio 14, `Theme.chip`, borde
  `m3OutlineVariant`, preview interior con superficies/acento reales,
  selección con borde 2 `m3Outline`, etiqueta 10); la paleta activa y el modo
  automático se reconcilian al resolver las 5 paletas.
- Tarjeta Barra y dock: selector Barra/Dock, vista previa de escritorio
  (fondo `surfaceContainer`, barra/dock con posiciones guardadas, radio 14/10),
  controles de modo/posición/ancho; tarjeta Música con Vinilo/Cassette;
  tarjeta Shell con estado y botón de actualización; notas en `textDim` 10–11.
- **Niri configs**: tablero 2×2 dentro del mismo `Flickable`, sin cabecera ni
  pie de categoría; `boardHeight = max(455, root.height)`; columnas
  asimétricas ~66 % / 34 % (`left = max(260, round((width - 10) * 0.66))`,
  `right = max(180, width - gap - left)`); las cuatro tarjetas son
  `ConfigCard` sin subtítulo/notas repetitivas; `contentSpacing` 0–6 en
  tarjetas densas; mensajes de error/aviso en una línea con `elide`; los
  controles usan variantes compactas (`SettingSwitch` 24/30, `SettingSlider`
  23, `DropdownChoice` 26, `StepperInput` 24). No negro puro en interiores:
  `Theme.chip`, `Theme.chipHover`, `m3OutlineVariant`,
  `Qt.darker(Theme.chip, 1.45)` para vistas previas. Bordes interiores solo
  de estado (`m3Primary` seleccionado / borde efectivo de ventana activa).
- Reglas de interacción: Monitores/Teclado llevan **Aplicar** (escriben
  configuración KDE); Comportamiento aplica al instante; los
  deslizadores emiten `moved` durante el arrastre y `committed` al soltar.

**Configs rápidas (`QuickSettingsPanel.qml`)**

- Fondo y estructura: `Flickable` raíz; `content` con
  `height: Math.max(scroll.height, 440)`; `RowLayout spacing 12`. Izquierda:
  héroe `Rectangle` tonal (no `StyledSurface`) ancho
  `max(256, min(300, 37 %))`, alto completo, radio **28**, `Theme.chip`; fondo
  de carátula del álbum en `ClippingRectangle` radio 28 con `Image` blur
  (`blur: 3.0`, `blurMax: 18`) + velo `Qt.rgba(Theme.surface, 0.34)` +
  `Spectrum` (`waveStyle: true`, `opacity 0.72`, altura media tarjeta).
  Derecha: columna de sliders (`spacing 8`) y rejilla de tiles debajo,
  `spacing 12`, estado al final.
- Héroe: fila de usuario 64 px (avatar 64 exterior/60 recortado circular,
  nombre 19 `DemiBold`, saludo 15 `fontJP` con punto de 6 px `m3Primary`);
  reloj de una línea con horas/minutos 56 px `Font.Black` (horas `text`,
  minutos `m3Primary`), día 11 `DemiBold` `letterSpacing 1`, fecha 12
  `textDim`, A.M./P.M. 12 `Bold` `m3Primary`; tarjeta alternable calendario/
  anillos de **96 px** radio `Theme.radius` (fondo tonal `Qt.alpha(Theme.chip,
  0.86)`, hover `Qt.alpha(Theme.chipHover, 0.94)`, sin borde); tarjeta
  alternable frase/música de **124 px** con el mismo fondo tonal; píldora de
  grabación 52×30 radio 15 (fondo tonal, `m3ErrorContainer` al grabar, icono
  14, chevron 11 con rotación `durFast`), con `FloatingMenu` hacia arriba de
  300 px.
- Sliders: tres `QuickSlider` (Volumen/Micrófono/Brillo; volumen hasta 150 %
  con marca del 100 % y tramo de exceso `Qt.darker(m3Primary, 1.6)`), altura
  62, radio 16, `Theme.chip`; iconos a la izquierda; porcentaje a la derecha;
  `expandable` solo en Volumen/Micrófono y tile de Bluetooth.
- Rejilla: `GridLayout` de 4 columnas, `columnSpacing 8`, `rowSpacing 8`,
  `uniformCellWidths/Heights: true`, `Layout.minimumHeight: 56`; 2 tiles
  anchas (`QuickTile` con `columnSpan: 2`: Bluetooth y Red) y 8
  `QuickMiniTile` (Estilo, Energía, Modo avión, Despierto, Luz nocturna,
  No molestar, Modo Marea y Sesión). Captura y grabación viven en el reloj y
  en la píldora de grabación del héroe. Las tiles anchas muestran icono 18,
  título 12 `DemiBold`, subtítulo 10; las mini icono 18 centrado, título 11
  `DemiBold`, estado 9; activo/`accented` = `m3Primary` con texto/icono
  `m3OnPrimary` (subtítulo al 75 %), inactivo `Theme.chip`, hover
  `Theme.chipHover`, sin backend `opacity 0.5` y sin acento.
- Desplegables: `FloatingMenu` se superpone (`z: 30`) pegado al disparador
  (6 px), radio `Theme.radius + 4`, `Theme.chip`, borde 1 `m3Outline`, padding
  8, apertura en fundido 220 ms `OutQuart` (sin escala ni ±5 px); solo uno
  abierto a la vez; clic fuera cierra;
  lista de audio/Bluetooth/WiFi se traga los clics para no cruzar a las tiles.
- Botones de icono y chevrons: círculos/áreas táctiles; hover `chipHover`,
  activo `m3Primary`; en Caparazón los objetivos táctiles crecen a ~36 px
  (pulsación larga abre submenús) sin cambiar el aspecto de escritorio.

**Calendario y notificaciones**

- `CalendarPanel`: `Row spacing 12`; tarjeta de mes radio 16 `Theme.chip` con
  cabecera de 30 px (badge G 24 radio 12, mes/año 17 `DemiBold`, botón hoy
  44×24 radio 12, flechas 24×24 radio 12 hover `chipHover`); fila de días de
  semana 16 px texto 10 `DemiBold` `textDim`; celdas de día con radio 10,
  seleccionado `m3Primary`/`m3OnPrimary`, hoy con borde 1 `m3Primary`, texto
  11 (`DemiBold` si hoy/seleccionado); punto de eventos 4 px y píldora de
  evento `Qt.alpha(m3OnPrimary, 0.22)`; columna derecha 220–280 con reloj 46
  `DemiBold`, píldora de clima 30 px radio 15 `m3Primary`, conmutador
  Notificaciones/Eventos de 28 px (botones radio 12, activo `m3Primary`,
  texto 10 `DemiBold`), tarjeta de lista radio 16 `Theme.chip` con márgenes
  14.
- `NotificationHistory`: tarjeta radio 16 `Theme.chip`; cabecera 22 px
  (título 13 `DemiBold`, botón volumen 22 radio 11, contador 22 radio 11
  `chipHover`); fila de volumen desplegable con `SettingSlider` compacto
  (alto 28, `durFast` 180/140 ms); botón "No molestar" y "Limpiar" en fila
  inferior de 34 px, radio 12, texto 10 `DemiBold`; lista de avisos con filas
  de 60 px, hover radio 12 `chipHover`, icono 38×38 radio 10
  `Qt.alpha(m3Primary, 0.24)`, título 11 `DemiBold` `text`, cuerpo/preview 9
  `textDim`, hora 8; máximo 2 avisos colapsados y botón "Ver N más"/"Ver menos"
  de 28 px radio 12; acciones de notificación viva en píldoras de 28 px radio
  12.
- El historial **siempre** guarda aunque esté activo "No molestar"; solo se
  silencian sonido y chip. "No molestar" y "Despierto" son estado global en
  `shell.qml`.

**Música**

- `MusicPanel`: álbum a la izquierda con `AlbumCover` + `VinylDisc`
  asomando; letra a la derecha **sin tarjeta** (texto `Theme.textDim` 13
  `Normal` para líneas inactivas y `Theme.text` 20 `Bold` para la activa, con
  crossfade y blur de las líneas lejanas), título del álbum 18 `Noto Serif`;
  tarjeta inferior única de 72 px radio 24 con
  `color: Qt.alpha(Theme.chip, 0.72)` y fila con tiempos, seek y controles
  (aleatorio/anterior/play-pausa/siguiente/repetir); modo compacto con
  portada/vinilo/espectro y pie de 52 px con línea de progreso de 2 px y
  controles que aparecen al hover (opacidad 0.38 en reposo).
- **Excepción permitida:** `SecondMenu` pinta detrás el fondo ambiental de
  Música (`ClippingRectangle` radio 24) con la carátula en `CrossfadeImage`
  + `MultiEffect` (`blurEnabled: true`, `blurMax: 110`, `saturation: 0.35`),
  opacidad `0.14/0.55` normal y `0.20/0.72` compacto según `lightSurface`, y
  degradados `Qt.alpha(Theme.surface, …)` que funden hacia la superficie. Solo
  se ve en la categoría Música y mientras `ambientActive`; es la única
  "carátula difuminada" de fondo de la base y está cubierta por
  `test_music_normal_layout.py`. No generalizar este recurso a otras
  categorías ni a AppMenu/ConfigCard.

**Diseño / Fondos / Monitor del sistema**

- Categorías con `ConfigCard` (o panel propio) y tokens; `DesignPanel`
  upstream: tablero con `columnGap 10`, `rowGap 8`, izquierda `max(250,
  round(62 %))`, derecha el resto, `boardHeight max(380, root.height)`;
  opciones de visualizador en tarjetas 72+ px radio 14, activo `m3Primary`,
  inactivo `chipHover`, icono 26, texto 11.
- `SystemMonitorPanel`: `Row spacing 12`; columna de métricas
  `max(168, min(200, 27 %))`, 6 tarjetas con radio 16 (`m3Primary` activa,
  `chip` normal, `chipHover` hover), etiqueta 10 `Medium`, valor 19
  `DemiBold`, mini gráfica; tarjeta grande radio 16 `Theme.chip`; fila de
  estadísticas 68 px radio 16 `Theme.chip`; popover de interruptores de
  anillos radio 16 `Theme.chip` borde 1 `m3Outline`, filas 30 px radio 10.
- Regla: cualquier panel nuevo (Fondos, Barra y dock, Batería) debe usar el
  mismo vocabulario de `ConfigCard` + tokens, no inventar tarjetas con otro
  radio/sombra/borde.

### 3.3 Controles y primitivas reutilizables

- **Chips de lista**: `Rectangle` radio `Theme.radius` o 12, alto 28; fondo
  `Theme.chip`; activo `m3SurfaceContainerHighest` + borde 2 `m3Primary` o
  relleno `m3Primary`/`m3OnPrimary`; `MouseArea` con `PointingHandCursor`.
- **Hover**: siempre dos capas (fondo base + capa de hover con
  `opacity: hover.hovered ? 1 : 0` y `Behavior on opacity` `durFast`); los
  botones que cambian de color (tiles, `QuickSlider` relleno, toggles) usan
  `ColorAnimation` con `Theme.durFast` `OutQuart`, pero **nunca** hacia
  `"transparent"`.
- **`SegmentedChoice`**: fila de segmentos con `options: [{ key, label }]`,
  `value`, `picked(key)`, `compact`; los segmentos inactivos sobre una
  tarjeta usan `internalbg` (en `caparazon` = `surfaceContainerHighest` =
  `chipHover`; no `chip`, que sería invisible sobre `ConfigCard` `chip`);
  activo `m3Primary`/`m3OnPrimary`; `ColorAnimation` `durFast`; etiquetas
  cortas (si no, catálogo en `Grid` + `Repeater`).
- **`DropdownChoice`**: cabecera 30/26 px radio 10/8 `internalbg` con borde 1
  por override (`m3OutlineVariant` cerrada, `m3Primary` abierta); lista
  flotante `z: 80`, radio `Theme.radius + 4`, `popup`, borde 1 `m3Outline`
  por override, padding 8, 6 filas visibles centradas en el valor actual,
  rueda y flechas `▴/▾` (18×14 radio 6 `chipHover`, texto 9 `m3Primary`),
  swatch 14/12 px; apertura en fundido 220 ms `OutQuart` (sin escala ni
  deslizamiento); elección cierra y emite; no
  empuja el layout ni crea scroll interno; el panel contenedor sube `z` al
  abrir.
- **`SettingSwitch` / `CompactToggle` / `ToggleRow`**: pista con `m3Primary`
  activo y `Theme.chip` o `chipHover` inactivo; asa circular con
  `m3OnPrimary` activo / `textDim` inactivo; animación de `x` y color
  `durFast`; `opacity 0.55` si no disponible; `MouseArea` en toda la fila.
- **`SettingSlider` / `QuickSlider`**: sin `Slider` de Qt; arrastre calcula
  por geometría de la pista; `moved` durante arrastre y `committed` al soltar
  en ajustes persistentes; pista `m3OutlineVariant`/`hairline`, relleno
  `m3Primary`, exceso `Qt.darker(m3Primary, 1.6)`, asa `m3Primary` con borde
  `Theme.surface` o `Theme.chip`; porcentaje calculado sobre el máximo normal
  (100 %).
- **`StepperInput`**: campo numérico con flechas `▴/▾`; confirma con Enter o
  `onEditingFinished`; emite `valueEdited` y no escribe por su cuenta;
  compacto oculta etiqueta y centra el número.
- **`ExpandableBlock`**: un solo driver `progress` para alto y opacidad;
  `clip: true`; visible mientras `expanded || progress > 0.01`; sin
  desplazamiento vertical.
- **`PillButton` / botón principal**: `DemiBold` 12, icono 15, alto 34;
  primario acento, secundario chip; estado deshabilitado atenuado.
- **`ConfigCard`**: único contenedor de tarjeta de configuración; el título
  no se recorta si hay acción a la derecha (`headerActionWidth`), subtítulo
  opcional, contenido por `default property alias`.
- **Listas**: `Repeater`/`Grid`/`Column` con `spacing: 4` para listas densas,
  `spacing: 8` dentro de controles, `spacing: 10` entre bloques del `Column`
  raíz; `ListView`/`GridView` solo para colecciones largas con scroll propio
  dentro de su panel.

### 3.4 Barra, dock, menú de sesión y notificaciones

- **Barra (`modules/bar/Bar.qml`)**: `PanelWindow` arriba/abajo/izquierda/
  derecha; acabado **sólido tipo Material 3, sin blur ni borde**; la ventana
  cubre todo el monitor (márgenes 0) y la superficie visible usa el ancho
  fraccional `barWidthFrac` centrado con `sideMargin` **en las tres formas**
  (`1.0` en Modo Marea); silueta "nacida del borde" con labio cóncavo:
  `radiusTop 18` en el filo, `radius 16` en las esquinas interiores,
  `barHeight 40`, `shadowPad 12` solo como aire de sombra. `shapeSideInset: 0`;
  `shapeEdgeInset` es 0 en `lip` y 4 px en `contained`/`pill`; los extremos
  del carril usan `sideMargin + radiusTop + padH` en `lip` y
  `sideMargin + 8` (`compactEdgePadding`) en no-labio. Radio de superficie:
  `lip` = `Theme.radius`; `contained` = `min(radius, 12)` (0 si recto);
  `pill` = `round(barHeight/2)` (0 si recto). Sombra §1.7. Grupos de módulos
  centrados en la franja visible (`barCenterY`, no en el frame con sombra).
  Botones base: `HoverChip` 28×26 radio 9 (transparente con hover
  `chipHover`); `PowerButton`/`QuickSettingsButton` 28×26 con círculo
  permanente 26×26 `Qt.lighter(Theme.chipHover, 1.3)` y hover
  `Qt.lighter(Theme.chipHover, 1.45)` (en Caparazón actual usan `StyledSurface`
  `chip`/`focus`; ver §5.2), icono 15; `VolumeChip` 28×26 radio 13
  con anillo de 2 px `m3Primary`/`hairline` y tramo de exceso
  `Qt.darker(m3Primary, 1.6)` que rodea el icono sin moverlo; `Workspaces`
  pastillas 26×26 con círculo `Qt.lighter(Theme.chipHover, 1.3)` y halo
  radial `m3Primary` (glow) solo en el escritorio activo enfocado, números
  kanji 15 `fontJP Bold`; `Clock` 12 h sin fondo propio (lo pone el padre);
  `NotificationChip`/`MediaChip` píldoras 26–30 px de alto, radio 9/10 (vertical
  círculo 26), `Theme.chip`, icono 16/22, texto 10 `DemiBold`/8 `textDim` y
  11/9; animación §2.5.
- **Esquinas de pantalla (`modules/corners/`)**: `ScreenCorners.qml` monta una
  `PanelWindow` overlay por monitor (`WlrLayershell.layer: Overlay`,
  `exclusionMode: Ignore`, `focusable: false`, máscara 0×0) con cuatro
  `ScreenCorner` (cuñas inversas) de tamaño `Theme.roundness + 4`; color
  `Theme.screenCornerColor` (token derivado de la sombra del perfil), nunca un
  hex. Se activan con `ThemeStyle.screenCorners` (por defecto `true`, switch
  en Forma); se ocultan si `roundness === 0`, `corners === "cut"` o hay una
  siempre visibles, incluso con ventanas a pantalla completa.
- **Dock (`modules/dock/Dock.qml`)**: `PanelWindow` en los cuatro bordes;
  variantes `default` (silueta espejo del labio con `GlassPath` en perfiles
  sólidos), `floating` (superficie separada con lift `clamp(margin+2, 6, 10)`
  y radio `min(dockHeight/2, radius+4)`) e `integrated` (hoy queda como dock
  pegado al filo con `StyledSurface`, sin labio ni margen flotante; no se
  dibuja dentro de la barra). Alto 52, sombra §1.7, superficie `Theme.surface`;
  fila centrada, `spacing 6`; `MusicWidget` 256×42 radio 12 `Theme.chip` (en
  vertical 44 de ancho, compacto con despliegue de controles 76 px al hover).
  `DockApp` 44×44 con icono 29 px (upstream 24): `Image` con
  `sourceSize 128` y `smooth`/`mipmap` dentro de un `Item` envuelto por
  `MultiEffect` para el recolor, resuelto con `IconResolver.appIcon()` contra
  el índice de temas/AppImage (espera `IconResolver.appIconsScanned` antes de
  pintar); `scale 1.07` y `y -1` al hover, tambaleo de rotación, halo
  `MultiEffect` solo hover (`shadowColor: Theme.glowColor`,
  `shadowBlur: 0.55`, `shadowOpacity 0.80`); estado de app abierta: icono
  `m3Primary` (claro: `iconTint`) y punto de 4 px (`m3Primary` enfocada,
  `textDim` resto, opacidad 0.65); contador de ventanas solo si >1. El recolor
  fraccional (`DockRecolor.js`) es opcional (`dockRecolor`/
  `dockRecolorStrength`).
- **Menú de sesión (`PowerMenu.qml`)**: overlay a pantalla completa con
  `BackgroundEffect.blurRegion` deliberado y scrim tokenizado
  (`Theme.scrimColor`, oscuro al 0.52); acciones
  circulares **sin tarjeta ni etiqueta**: icono 150 px (`implicitSize`),
  área 128×128, `Row spacing 36`, iconos `iconTintMuted` en reposo y
  `m3Primary` en hover; sin círculo de fondo (el icono es el protagonista);
  animación de entrada §2.5; despedida serif CJK JP con glow/sombra y
  `farewellHold 900`; `exclusiveZone: -2` para ignorar zonas exclusivas con
  DPR escalado.
- **Notificaciones**: `NotificationChip` en la barra (`StyledSurface`
  `variant: "chip"`, radio 9 en horizontal y círculo 26 en vertical,
  `width: active ? min(260, content.implicitWidth + 16) : 0`, entrada 280 ms
  `OutBack` / salida 150 ms `InCubic`, `scale 0.84 + 0.16 * presence`,
  desplazamiento 6 px, `Esc`/clic descarta, `expireTimeout` respeta el D-Bus
  con 5 s por defecto, se detiene al hover) y `NotificationHistory` en el
  menú secundario con "No molestar" y "Limpiar". El servidor es único en
  `shell.qml`; "No molestar" suprime el chip pero no el historial.

### 3.5 Estructura de Configs y hosts

- Los paneles de categoría son `Item`/`Flickable`; el menú secundario es el
  dueño del único scroll visible de cada categoría. Los hosts de subpaneles
  usan `Loader` y `implicitHeight`; nunca anidar `Flickable` dentro de
  `Flickable` salvo el caso explícito de un panel que ocupe el alto del menú y
  gestione su propio scroll (p. ej. Configs rápidas), con
  `interactive: contentHeight > height`.
- Los mensajes de estado/errores van al final del panel, una línea con
  `elide: Text.ElideRight`; error `Theme.m3Error`, aviso `Theme.textDim`.
- Los diálogos modales (p. ej. `CalendarLinkDialog`) usan superficie de
  tarjeta `Theme.chip`/`Theme.surface`, borde 1 `m3Outline`, radio 24, velo
  `Qt.alpha(Theme.shadowColor, 0.66)` y botones con el mismo lenguaje de
  `PillButton`/botón principal.

---

## 4. Anatomía de una pantalla: reglas de composición

1. Fondo de tarjeta de menú: `Theme.surface` (no `m3Surface` lowest), borde
   1 `m3OutlineVariant`, radio 24, sombra §1.7.
2. Contenido sobre tarjeta: `Theme.chip` para tarjetas/tiles/raíl; `Theme.chip`
   / `chipHover` para filas y chips; `m3Primary` para selección o acción
   principal; `m3SurfaceContainerHighest` para selección fuerte cuando no se
   usa acento.
3. Jerarquía de texto: título principal 14–20 `DemiBold`/`Bold`;
   secciones/etiquetas 10–11 `DemiBold`/`Medium` `textDim`; cuerpo 11–13;
   ayudas 10 `textDim`. No más de dos tamaños dominantes por tarjeta.
4. Densidad: padding de tarjeta 14–16; separación entre tarjetas 8–12;
   separación entre controles 8; filas 28–52 según contexto; alturas táctiles
   de Caparazón (36 px) solo en variantes táctiles explícitas, no en la base
   visual.
5. Iconografía: icono 18 en chips/tiles, 16 en filas, 14–15 en botones
   pequeños, 24 en cabeceras grandes, 42–50 en AppTile/detalle; siempre
   centrado en su contenedor (`anchors.centerIn: parent`) y con el tinte que
   corresponde al estado.
6. Responsive: la tarjeta crece con la pantalla según §2.2 y el panel decide
   `interactive`; los textos usan `elide` y los controles `Layout.fillWidth`
   antes que anchos fijos.
7. Accesibilidad visual: foco con 1 px `m3Primary` (búsqueda, desplegable
   abierto, campos); deshabilitado con `opacity` 0.35–0.55 según componente;
   nunca comunicar estado solo con movimiento.

---

## 5. Qué añadió Caparazón y qué hacer con ello

### 5.1 Inventario y veredicto

| Añadido de Caparazón | Archivos | ¿Rompe la filosofía original? | Veredicto |
|---|---|---|---|
| Ejes **Forma / Estilo visual / Paleta** y catálogo de 12 perfiles | `theme/StyleProfiles.js`, `theme/ThemeStyle.qml`, `theme/Theme.qml`, `modules/secondmenu/AppearancePanel.qml`, `FormaPanel.qml`, `StyleProfilesPanel.qml` | No, si son opcionales y la base `caparazon` es fiel | **Conservar** como ejes independientes. `caparazon` debe resolver exactamente a los tokens de §2. Los 11 perfiles extra son estilos opcionales. |
| `StyledSurface` con `linear`, `radial`, `halftone`, opacidad y borde | `components/StyledSurface.qml`, `theme/StyleProfiles.js` | Sí si se usa como camino base o altera tonos de `caparazon`; aceptable en perfiles opcionales y vistas previas | **Conservar solo como capa opcional**. Prohibido que la base dependa de degradados/halftone/cristal. Ya expone overrides de borde (`borderWidth`, `borderColor`) para reproducir los bordes canónicos de §1.8. |
| `StyledSurface` en tarjeta/raíl/chips de AppMenu y SecondMenu, `ConfigCard`, controles y paneles | `AppMenu.qml`, `SecondMenu.qml`, `ConfigCard.qml`, `SegmentedChoice.qml`, `DropdownChoice.qml`, `SettingSwitch.qml`, `SettingSlider.qml`, `StepperInput.qml`, `QuickSettingsPanel.qml`, `NotificationHistory.qml`, `CalendarPanel.qml`, `MusicPanel.qml`, `ShellConfigPanel.qml`, `BarDockPanel.qml`, etc. | Corregido en la base: `caparazon` ya mapea `focus`/`internalbg` a `surfaceContainerHighest` (`chipHover`) y `popup` a borde 1 `outlineVariant`; sigue siendo un riesgo si un perfil o un componente nuevo no conserva esa equivalencia | **Conservar con contrato de tokens**: toda superficie base debe resolver en `caparazon` a los colores/radios/bordes de §2. No añadir variantes de perfil ni dependencias de degradados/halftone a componentes base sin opt-in. |
| Tarjetas internas del héroe de Configs rápidas | `QuickSettingsPanel.qml` (`insightBackground`, `phraseBackground`, `recordPill`) | Corregido: vuelven a `Rectangle` tonal translúcido (`Qt.alpha(Theme.chip, 0.86)` / `Qt.alpha(Theme.chipHover, 0.94)` sin borde) y `m3ErrorContainer` al grabar | **Mantener** ese camino clásico; no sustituirlo por `StyledSurface` en la base. |
| Círculo permanente `StyledSurface` fuera de sitio en `PowerMenu` | `modules/bar/PowerMenu.qml` | Corregido: upstream declara "sin círculo de fondo"; el icono es el único protagonista | **Mantener** el icono 150 px sin círculo, con tinte/hover y spring, y conservar el scrim/farewell tokenizado. |
| `NotificationChip` | `modules/bar/NotificationChip.qml` | Corregido respecto a los contratos visuales upstream (`radius ... : 9`, `280/150`, `OutBack/InCubic`, `.84+.16`, `6 px`) | **Mantener** forma y movimiento canónicos; conservar las mejoras funcionales (limpieza HTML, icono `image`, pausa de expiración al hover, `maxWidth`). |
| `RailButton` | `modules/appmenu/RailButton.qml` | Corregido: el icono seleccionado conserva `iconTintMuted` y el hover pasa a `iconTintHover`; solo la píldora es acento | **Mantener** el tinte apagado/hover; el fondo de selección sigue siendo acento. |
| `ConfigIcon` basado en `LineIcon` (en vez de `Canvas` upstream) y familia `LineIcon`/`LineIcons.js` | `modules/secondmenu/ConfigIcon.qml`, `modules/icons/LineIcon.qml`, `LineIcons.js`, `assets/icons/line/*.svg` | No si cumple `AGENTS.md` (trazo 1.8, 24×24, tintes de tema) | **Conservar**: es identidad de Caparazón y ya está regulada por `AGENTS.md` y `test_line_icons.py`. No sustituir iconos de apps/tema. |
| Marca: logo `assets/caparazon-logo.svg`, kanji `猫` en Apariencia, categoría "Configs de Caparazón Shell", etiquetas bilingües/alias | varios | No (marca, no lenguaje visual) | **Conservar**; los identificadores técnicos siguen siendo `caparazon-*` por compatibilidad. |
| Nuevas categorías y paneles: `barra-dock` (`BarDockPanel.qml`), `fondos` (`WallpaperPanel.qml`), tarjeta `Batería` (`ShellConfigPanel.qml`, `BatterySettings.qml`, `BatteryIndicator.qml`) | `modules/secondmenu/*`, `modules/wallpaper/*`, `modules/bar/BatteryIndicator.qml` | No si usan `ConfigCard`/tokens; sí si añaden tarjetas con otro idioma, alturas fijas o degradados decorativos | **Conservar funcionalidad**; alinear con §3 (usar `ConfigCard`, `implicitHeight`, `Flickable` único, tokens; los degradados solo en vistas previas de paleta/escritorio). |
| Fondo de pantalla propio (`WallpaperLayer`, `WallpaperPanel`, carpetas elegidas por el usuario) y fuente de paleta desde wallpaper | `modules/wallpaper/*`, `theme/WallpaperSettings.qml`, `caparazon-wallpaper`, `ThemeStyle.paletteSource` | No para el estilo de menús: vive detrás de todo; el menú sigue opaco. Las carpetas no tienen rutas fijas: se añaden con `kdialog`/`zenity` desde `WallpaperPanel` y se guardan en `wallpaper.json` | **Conservar** como función; no usar blur de pantalla completa por fotograma ni hacer depender la legibilidad de menús del fondo. No reintroducir carpetas por defecto hardcodeadas. |
| Persistencia de notificaciones/acciones y estado rápido | `caparazon-state`, `shell.qml`, `NotificationHistory.qml` | No (funcional) | **Conservar**; la UI debe seguir el patrón de tarjeta `Theme.chip`. |
| Protección auditiva, mezclador por app, emparejar/olvidar WiFi/Bluetooth, pulsación larga, objetivos táctiles ≥36 px, arrastre de módulos, smart-hide de ventanas, overlays de captura | `QuickSettingsPanel.qml`, `AudioDeviceMenu.qml`, `WifiNetworkMenu.qml`, `BluetoothDeviceMenu.qml`, `QuickSlider.qml`, `QuickTile.qml`, `Bar.qml`, `BarLayout.qml`, `DockApp.qml`, etc. | No (funcional/táctil) | **Conservar**. Mantener el aspecto de escritorio canónico (los tamaños táctiles son áreas de impacto, no agrandar glifos/radios base sin justificarlo). |
| Recolor y alta resolución de iconos del dock (29 px, `Image` 128 px + envoltorio `MultiEffect`, índice de apps) | `modules/dock/DockRecolor.js`, `DockApp.qml`, `modules/icons/IconResolver.qml`, `BarDockPanel.qml` | Parcial: upstream usa icono 24 px y tinte simple (`iconTint`/`m3Primary`), sin colorización fraccional; la resolución y nitidez de iconos de app son mejoras compatibles | **Conservar como opción compatible** (`dockRecolor`, `dockRecolorStrength`, visible en Barra y dock). `IconResolver.appIcon()` resuelve contra el índice de temas rectangulares/Flatpak/AppImage con el icono de mayor rango y `DockApp` espera `appIconsScanned`; `Image` usa `sourceSize 128` + `smooth`/`mipmap` dentro de un `Item` que envuelve el `MultiEffect`. Documentar el tamaño 29 px como identidad Caparazón o mantener camino clásico 24 px si se pide fidelidad estricta. |
| Perfiles con sombras duras/rectas, cortes 45°, colores fijos y tipografías mono/condensadas (12 perfiles: Caparazón, 7 Ambxst, Lithic, Material, Adwaita, Fluent) | `StyleProfiles.js`, `StyledSurface.qml` | Solo si se aplican al perfil `caparazon` o a componentes base sin opt-in | **Conservar como estilos opcionales**. No son la base; sus pruebas (`test_style_profiles.py`, `test_ryoku_styles.py`, `test_shell_shape.py`, `test_bar_dock_surfaces.py`) son el contrato del eje Estilo visual/Forma. Nombres visibles sin prefijo «Ryoku». |

### 5.2 Estado de la base actual (perfil `caparazon`): correcciones y pendientes

Las regresiones detectadas en la revisión inicial ya se corrigieron en la base;
se conserva aquí el registro para que no vuelvan a introducirse:

1. **`theme/StyleProfiles.js` — perfil `caparazon` (corregido)**: `focus` e
   `internalbg` son `surfaceContainerHighest` (`Theme.chipHover`) y `popup`
   lleva borde 1 `outlineVariant`; `primary`/`primaryFocus` usan `primary` y
   `fgPrimary`. Así los hover `variant: hover ? "focus" : "chip"` se separan
   del chip y los fondos interiores respetan la jerarquía upstream. Mantener
   estos valores bajo contrato de test.
2. **`SegmentedChoice.qml` (corregido)**: inactivo `variant: "internalbg"`
   (en `caparazon` = `chipHover`), activo `primary`; sobre `ConfigCard` el
   segmento inactivo vuelve a verse.
3. **`DropdownChoice.qml` (corregido)**: cabecera `internalbg` con borde 1 por
   override (`m3OutlineVariant` cerrada, `m3Primary` abierta) y lista `popup`
   con borde 1 `m3Outline`; `StyledSurface` expone `borderWidth`/`borderColor`
   para esos overrides.
4. **`QuickSettingsPanel.qml` (corregido)**: `insightBackground` y
   `phraseBackground` son `Rectangle` con `Qt.alpha(Theme.chip, 0.86)` /
   `Qt.alpha(Theme.chipHover, 0.94)`; `recordPill` usa `chip`/`chipHover` y
   `m3ErrorContainer` al grabar. (Upstream aplica alfa `.88/.96` al error; la
   diferencia es mínima y puede mantenerse tokenizada.)
5. **`PowerMenu.qml` (corregido)**: eliminado el círculo `StyledSurface` de
   116 px; quedan icono 150 px, hit 128×128, `Row spacing 36`, spring y
   scrim/farewell tokenizado.
6. **`NotificationChip.qml` (corregido)**: radio 9 horizontal / círculo 26
   vertical, `presence` 280 ms `OutBack` / 150 ms `InCubic`,
   `scale 0.84 + 0.16 * presence` y desplazamiento 6 px. Queda un detalle
   menor: `Behavior on width` usa 300/220 ms en vez del `Theme.dur` (220 ms)
   de upstream.
7. **`RailButton.qml` (corregido)**: icono seleccionado con `iconTintMuted`,
   hover con `iconTintHover`; solo la píldora de selección es acento.
8. **Barra y dock (corregido en forma; pendientes acotados)**: la barra cubre
   todo el monitor, las tres formas usan el mismo `barWidthFrac` centrado sin
   `shapeSideInset`, `shapeEdgeInset` es 0/4 y los extremos no-labio usan
   `compactEdgePadding: 8`; `screenCorners` está implementado en
   `modules/corners/`. Siguen como diferencias: `PowerButton`/
   `QuickSettingsButton` usan `StyledSurface` `chip`/`focus` en vez del
   círculo `Qt.lighter(Theme.chipHover, 1.3 / 1.45)` de upstream; `DockApp`
   usa 29 px, resolución por índice `IconResolver.appIcon()` e `Image` 128 px +
   `MultiEffect`, en vez de 24 px y tinte simple (identidad Caparazón asumida);
   `integrated` es hoy un dock pegado al filo, no una cápsula dentro de la
   barra; y la máscara de la barra aún abarca el ancho completo del monitor en
   lugar de la superficie visible (ver `docs/caparazon-style-audit.md`).
9. **`ConfigCard.qml` / menús (corregido)**: las tarjetas usan
   `StyledSurface card`/`popup`/`rail` y en `caparazon` resuelven a
   `Theme.chip`/`Theme.surface`, radios 16/24/18 y bordes 0/1/0. Mantener el
   perfil `caparazon` sólido: no añadir degradados/halftone/cristal a la base.
10. **`ShellConfigPanel.qml` (pendiente)**: conserva alturas fijas
    (`batteryCardHeight: 148` y alturas de tablero); `DESIGN.md` prohíbe
    alturas fijas de contenido. Migrar a `implicitHeight`/alturas derivadas
    del alto visible como upstream.
11. **Forma y ejes (ampliados)**: `ThemeStyle` persiste
    `shapeBar/shapeDock/shapeCorners/screenCorners`; `FormaPanel` incluye el
    switch «Esquinas de pantalla». `screenCorners` se oculta si
    `roundness === 0` o `corners === "cut"`; permanecen visibles siempre.
12. **Fondos (corregido)**: `theme/WallpaperSettings.qml` arranca con
    `folders: []` sin rutas fijas; el usuario añade/quita carpetas desde
    `WallpaperPanel` (selector `kdialog`/`zenity`) y se guardan en
    `~/.config/caparazon/wallpaper.json`. No reintroducir `~/Pictures/...`.
13. **KDE (integrado)**: `install.sh` instala el tema global Caparazón en
    `$XDG_DATA_HOME` (`caparazon-kde-theme --install --sync --no-apply`)
    y crea el comando `caparazon-kde-theme`; detalles y fallbacks en
    [`kde-theme.md`](kde-theme.md).

---

## 6. Reglas operativas para agentes

### 6.1 Al crear o modificar UI

- **Antes de escribir**: identifica el componente canónico upstream más
  cercano y copia su estructura/valores (no su código si ya está en Caparazón:
  adapta); comprueba si el elemento es base (`caparazon`/tokens) u opcional
  (`StyledSurface`/perfil). En la base puedes usar `Rectangle` + `Theme.*` o
  `StyledSurface` con la variante semántica si `caparazon` resuelve exactamente a
  los tokens canónicos; en vistas previas usa `StyledSurface` con
  `profileId`, y en el resto, la superficie activa del perfil.
- **Colores**: solo tokens de `Theme.qml`. Si un color no existe, se añade al
  tema (y a los 12 perfiles si es de superficie) o se deriva con
  `Qt.darker`/`Qt.lighter`/`Qt.alpha` a partir de un token; nunca un literal
  hex/rgba constante. Los únicos hex admitidos son datos externos (paleta de
  Google Calendar en `CalendarLinkDialog.qml`) y los colores de perfiles en
  `StyleProfiles.js`.
- **Superficies**: `Theme.chip` para tarjetas/tiles/chips; `Theme.chipHover`
  para hover/fondo interior; `Theme.surface` para tarjeta de menú, barra,
  dock y burbujas; `m3Primary`/`m3OnPrimary` para acento/selección; no
  inventar "glass", "blur", "gradient" ni `color: "transparent"` animado.
- **Bordes**: 1 px `m3OutlineVariant` solo en el contorno de tarjeta de menú;
  1 px `m3Outline` en flotantes; 1 px `m3Primary` en foco/abierto; cero
  bordes en tarjetas, raíl y chips. Si usas `StyledSurface`, verifica que el
  perfil activo pinta el borde que toca (o pásale override).
- **Tipografía**: `Theme.fontUI`/`fontJP`/`fontSerif`; pesos y tamaños de §2.3;
  no usar `Theme.fontIcon` ni glifos de iconos.
- **Layout**: un `Flickable` por vista, `implicitHeight` en hosts, sin
  alturas fijas de contenido; `MouseArea` + `HoverHandler`; `clip: true` en
  scrolls; `boundsBehavior: Flickable.StopAtBounds`.
- **Animación**: `Theme.durFast` (130) y `Theme.dur` (220) para micro;
  apertura/cierre de menús 260/170 con las curvas de §2.5; nunca animar
  `shadowOpacity`; no añadir animaciones nuevas sin justificar.
- **Interacción**: `PointingHandCursor` en todo lo clicable; foco de teclado
  en AppMenu/desplegables; estados disabled atenuados; clic fuera cierra
  flotantes; un solo flotante abierto a la vez.
- **Iconos**: si añades un icono de cromo, sigue `AGENTS.md` (SVG 24×24,
  trazo 1.8, manifiesto y alias, `LineIcon` + respaldo `IconResolver`); si es
  icono de app/tema, `IconResolver` sin lineal.
- **Tests**: no debilites aserciones para esquivar una regresión. Si un
  requisito cambia de verdad (p. ej. se acepta un perfil opcional o una
  mejora táctil), actualiza el test de contrato concreto y añade uno que fije
  la base `caparazon` (tonos, bordes, radios, tiempos). No edites tests de otro
  ámbito para hacer pasar el tuyo.
- **Entorno**: nada de tocar host, `sudo`, instalar ni ejecutar la shell real;
  nada de commit/push/rebase; usar `tmp_path`/`/tmp/opencode` en tests.
  Comando de referencia de tests (ajusta dependencias locales):
  ```sh
  env -u XDG_CONFIG_HOME -u XDG_CACHE_HOME -u XDG_DATA_HOME -u XDG_DATA_DIRS \
      -u XDG_STATE_HOME -u XDG_CURRENT_DESKTOP \
      PATH="/tmp/opencode/node/bin:$PATH" PYTHONPATH=/tmp/opencode/pydeps \
      python3 -m pytest -q tests/test_menus_no_blur.py \
      tests/test_menus_animacion.py tests/test_config_panel_design.py \
      tests/test_quick_settings_qml.py tests/test_category_rail_contrast.py \
      tests/test_theme_tokens.py tests/test_shell_style.py \
      tests/test_menu_surfaces.py tests/test_style_profiles.py \
      tests/test_style_selector.py tests/test_shell_shape.py \
      tests/test_bar_dock_surfaces.py tests/test_buttons_theme_appmenu_bar_dock.py \
      tests/test_buttons_theme_secondmenu_music.py tests/test_line_icons.py
  ```

### 6.2 Lista de comprobación antes de entregar

- [ ] `profileId == "caparazon"` + Forma `auto`: menús, tarjetas, raíl, chips,
      controles y barra/dock se ven como Caparazón (tonos §2.1, radios §2.4,
      bordes §1.8, sombra §1.7, tipografía §2.3, movimiento §2.5).
- [ ] Hover visible en **todos** los controles base (capas de opacidad,
      `focus` = `chipHover` en `caparazon`), sin pasar por negro.
- [ ] Sin gradientes/halftone/cristal/blur fuera de las excepciones §5 o de
      perfiles opcionales; sin `BackgroundEffect` en AppMenu/SecondMenu; sin
      scrim en AppMenu/SecondMenu.
- [ ] Un solo `Flickable` por panel; hosts con `implicitHeight`; sin alturas
      fijas de contenido; `interactive: contentHeight > height`.
- [ ] Ejes Forma / Estilo visual / Paleta siguen siendo independientes:
      cambiar paleta no cambia perfil/forma; cambiar perfil no pisa forma;
      cambiar forma no pisa paleta.
- [ ] No hay hardcodes hex/rgba constantes ni `QtQuick.Controls` en QML de UI.
- [ ] Iconos lineales registrados en `LineIcons.js` y con respaldo del tema;
      iconos de app sin sustituir.
- [ ] Tests de contrato ejecutados y actualizados solo donde el requisito
      cambió; sin tocar tests ajenos.
- [ ] Sin cambios en host, sin commits/push, sólo archivos permitidos.

---

## 7. Checklist de menús y estilo (componentes actuales de Caparazón)

Antes de implementar o ajustar cualquier menú, tarjeta o forma, repasa estos
puntos concretos (el detalle canónico está en §1–§3):

**Base y tema**

- [ ] El caso por defecto es `profileId === "caparazon"` con Forma `auto`;
      compruébalo en `theme/StyleProfiles.js` (perfil `caparazon`) y `Theme.qml`.
      No metas colores, radios ni sombras propios de un perfil opcional en
      componentes base.
- [ ] Colores sólo con `Theme.*` (`surface`, `chip`, `chipHover`, `m3Primary`,
      `m3OnPrimary`, `m3Outline*`, `m3Error*`, `text`, `textDim`); nada de hex,
      `Qt.rgba()` constante ni `"transparent"` interpolado. Opacidades sólo con
      `Qt.alpha(token, …)`/`Qt.darker`/`Qt.lighter` justificados.
- [ ] Sin `QtQuick.Controls`. Interacción con `MouseArea`, `HoverHandler`,
      `Flickable`, `ListView`/`GridView` y los controles propios.
- [ ] Hover con dos capas y `opacity` animada (`Theme.durFast`, `OutQuart`);
      si se anima color, nunca hacia `"transparent"`. Duraciones: `durFast`
      130 ms, `dur` 220 ms; apertura/cierre de menús 260/170 ms.

**AppMenu (`modules/appmenu/AppMenu.qml`)**

- [ ] `PanelWindow` overlay transparente, sin `BackgroundEffect` ni scrim;
      tarjeta `cardWidth = min(860, max(640, 60 %))`, `cardHeight = min(620,
      max(460, 62 %))`, radio `cardRadius = roundness + 8` (24 en `caparazon`),
      fondo `StyledSurface variant: "popup"` (borde 1 `outlineVariant` en
      `caparazon`) y sombra `cardFx` §1.7.
- [ ] Raíl `railWidth 60`/`railInset 8` (44 px visibles), radio 18,
      `variant: "rail"` sin borde; búsqueda 46 px, pestañas de modo 38/19 dentro
      de caja 46, `AppTile` 106×108 con hover por opacidad en `Rectangle`
      `chipHover`, detalle radio 18 y `PillButton` alto 34.
- [ ] Un solo `Flickable` por panel/vista; `boundsBehavior:
      Flickable.StopAtBounds`; `Esc` cierra; el foco de teclado manda según
      `InputMode.js`; `LineIcon` para cromo y `IconResolver` para iconos de app.

**SecondMenu (`modules/secondmenu/SecondMenu.qml`) y ConfigCard**

- [ ] Mismo cromo que AppMenu: tarjeta `min(800, max(620, 55 %))` ×
      `min(550, max(430, 70 %))`, radio `roundness + 8`, `StyledSurface
      "popup"`, sin blur/scrim; raíl `variant: "rail"`.
- [ ] Categorías actuales: `rapidas`, `barra-dock`, `calendario`, `musica`,
      `fondos`, `sistema`, `configs` (glifo `猫`, «Configs de Caparazón Shell») y
      `escritorio` en KDE. No cambies el lenguaje visual de una
      categoría nueva: usa `ConfigCard`/tokens.
- [ ] `ConfigCard`: `StyledSurface variant: "card"` con radio
      `Theme.radiusCard` (16 en `caparazon`, sin borde ni sombra); badge 34×34
      radio 11 `m3Primary` + `ConfigIcon`/glifo `猫`; cabecera márgenes 16,
      `topMargin 14`, contenido `topMargin 8`, `bottomMargin 14`,
      `contentSpacing 8`; `implicitHeight` manda (no fijar la altura de la
      tarjeta). Paneles dentro de `SecondMenu` deben ser `Item`/`Flickable`
      con `implicitHeight` y un solo scroll; mensajes al final con `elide`.

**Controles compartidos**

- [ ] `SegmentedChoice`: alto 44 (compacto 24), radio de segmento 12/9,
      activo `primary`, inactivo `internalbg` (`chipHover` en `caparazon`),
      `showBorder: false`, etiquetas cortas.
- [ ] `DropdownChoice`: cabecera `internalbg` con `borderWidth: 1` y
      `borderColor` `m3Primary` abierta / `m3OutlineVariant` cerrada; lista
      `variant: "popup"`, radio `Theme.radius + 4`, `borderWidth: 1`,
      `borderColor: m3Outline`, `z: 80`, sin scroll interno (máx. 6 filas);
      elección cierra y emite `picked`.
- [ ] `SettingSwitch`/`CompactToggle`/`ToggleRow`/`SettingSlider`/`StepperInput`:
      pista y fondo con `internalbg`/`chipHover`/`primary`, sin colores hex;
      controles persistentes emiten al soltar/confirmar (`committed`,
      `valueEdited`), no escriben por su cuenta.
- [ ] `StyledSurface`: usa la variante semántica (`card`, `popup`, `rail`,
      `chip`, `primary`, `focus`, `internalbg`, `bar`, `dock`); `radius: -1`
      para el radio del perfil y `profileId` sólo en vistas previas. Los
      overrides de borde son `borderWidth`/`borderColor`; la sombra/glow no va
      dentro de `StyledSurface`. En `caparazon` debe equivaler a tokens §2.

**Barra, dock, Forma y esquinas**

- [ ] Barra: la ventana `PanelWindow` cubre todo el monitor; la superficie
      visible se centra con `sideMargin` a partir de `barWidthFrac` en las 3
      formas (`lip`/`contained`/`pill`), `shapeSideInset = 0`; `shapeEdgeInset`
      0 en `lip` y 4 en `contained`/`pill`; extremos del carril
      `sideMargin + radiusTop + padH` (labio) o `sideMargin + 8`
      (`compactEdgePadding`, no-labio); radio de superficie según forma
      (`radius`, `min(radius,12)`, `round(barHeight/2)`). No metas `shadowPad`
      en el contenido ni re-añadas sangrías laterales.
- [ ] `screenCorners`: se activa con `ThemeStyle.screenCorners` (switch en
      `FormaPanel`), exige `Theme.roundness > 0 && !Theme.cutCorners`, usa
      `Theme.screenCornerColor` y `ScreenCorners.qml` por monitor, y no debe
      recibir entrada (máscara 0×0, `focusable: false`). Ocúltala en pantalla
      completa.
- [ ] Dock: `DockApp` 44×44 con icono 29 px resuelto por
      `IconResolver.appIcon()` (índice rectangular/Apps, espera
      `appIconsScanned`), `Image` `sourceSize 128` + `smooth`/`mipmap` dentro
      de un `Item` con `MultiEffect` de recolor; `scale 1.07`/`y -1` en hover,
      halo sólo en hover, punto de abierta 4 px; variantes `default` (labio),
      `floating` (lift `clamp(margin+2,6,10)`) e `integrated` (hoy pegada al
      filo, no dentro de la barra). No dupliques `shadowPad` en la superficie
      visible (pendiente conocido).
- [ ] Ejes independientes: cambiar Paleta no toca perfil/forma; cambiar perfil
      no pisa `shapeBar/shapeDock/shapeCorners/screenCorners`; cambiar Forma no
      pisa paleta. `shapeCorners: "cut"` no debe dejar arcos redondeados
      sueltos en barra/dock clásicos (revisar `classicBar`/`classicDock`).

**Iconos y verificación**

- [ ] Cromo/estado: `LineIcon` + SVG 24×24 trazo 1.8 con `LineIcons.js` y
      alias; respaldo `IconResolver.firstOf(...)` sólo si `!LineIcon.available`.
      Iconos de apps/tema/notificaciones: `IconResolver.resolved/source/
      firstOf` o `IconResolver.appIcon()`; nunca sustituir el icono de una app
      por un pictograma lineal.
- [ ] Tintes: `Theme.iconTint`, `iconTintMuted`, `iconTintHover`,
      `m3OnPrimary` o `Theme.surfaceItemColor(...)`; nunca `Theme.text`/
      `textDim` para iconos.
- [ ] Verifica en `profileId == "caparazon"` + Forma `auto` antes de entregar y
      ejecuta los tests de estilo/menús aplicables (comando de §6.1). No
      debilites aserciones para esquivar una regresión; si cambias un
      contrato, actualiza el test específico y añade uno de base `caparazon`.

---

## 8. Apéndice: referencias rápidas de archivos upstream

| Área | Archivo upstream | Valores clave |
|---|---|---|
| Tema | `theme/Theme.qml`, `theme/MatugenPalette.qml`, `theme/ThemeStyle.qml` | 17 roles opacos; `durFast 130`, `dur 220`, `radius 16`, `radiusTop 18`, `padH 14`, `barHeight 40`, `dockHeight 52`, `shadowPad 12`, fuentes Noto; 5 paletas; modo automático por hora |
| Menú central | `modules/appmenu/AppMenu.qml`, `AppTile.qml`, `RailButton.qml`, `PillButton.qml`, `HoverChip.qml` | tarjeta 860×620/24, raíl 60/8/18, búsqueda 46, pestañas 38/19, celdas app 108, `AppTile` 106×108, detalle 18/chip, emoji 52, portapapeles 140, tileMenu 244/20/32 |
| Menú secundario | `modules/secondmenu/SecondMenu.qml`, `ConfigCard.qml`, `ShellConfigPanel.qml`, `NiriConfigsPanel.qml`, `QuickSettingsPanel.qml`, `CalendarPanel.qml`, `NotificationHistory.qml`, `MusicPanel.qml`, `DesignPanel.qml`, `SystemMonitorPanel.qml` | tarjeta 800×550/70 %/24, raíl 60/8/18, `ConfigCard` 16/chip, tablero 2 columnas, Configs rápidas 440 mín./héroe 37 %/radio 28, tarjetas hero 96/124, rejilla 4×56 mín., `FloatingMenu` 20/borde `m3Outline`, Música 72/24/alpha.72, ambiente radio 24/blur 110/sat .35 |
| Controles | `SegmentedChoice.qml`, `DropdownChoice.qml`, `SettingSwitch.qml`, `SettingSlider.qml`, `StepperInput.qml`, `CompactToggle.qml`, `ToggleRow.qml`, `QuickTile.qml`, `QuickMiniTile.qml`, `QuickSlider.qml`, `ExpandableBlock.qml`, `PositionPicker.qml`, `ScalePicker.qml` | ver tabla §2.4 |
| Barra / dock / sesión | `modules/bar/Bar.qml`, `PowerMenu.qml`, `NotificationChip.qml`, `MediaChip.qml`, `VolumeChip.qml`, `Workspaces.qml`, `modules/dock/Dock.qml`, `DockApp.qml`, `MusicWidget.qml`, `modules/corners/ScreenCorners.qml` | labio `radiusTop 18`, barra 40/88 % (misma fracción en 3 formas; inset 0/4; padding compacto 8 no-labio), dock 52, sombra `.30/.45/2/32`, icono sesión 150/sin círculo, scrim `.52` + blur deliberado, dock icon 24 (upstream; Caparazón 29 con `Image` 128 + `MultiEffect`), cuñas de pantalla `roundness+4` con `Theme.screenCornerColor` |
| Tests de contrato | `tests/test_menus_no_blur.py`, `test_menus_animacion.py`, `test_config_panel_design.py`, `test_quick_settings_qml.py`, `test_category_rail_contrast.py`, `test_theme_tokens.py`, `test_shell_style.py`, `test_dock_layout.py`, `test_app_tile_ghost.py`, `test_icon_tint.py`, `test_music_normal_layout.py`, `test_music_compact.py`, `test_notification_chip.py`, `test_bar_horizontal_centering.py`, `test_second_menu_wiring.py`, `test_screen_corners.py`, `test_kde_theme.py` | fijan valores y prohibiciones citados en esta guía (los dos últimos para Forma/esquinas y tema KDE) |

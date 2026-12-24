# Referencias de estilo para Caparazón Shell

Fecha de consulta: **2026-12-23** (actualizado **2026-12-24**). Alcance: investigación de solo lectura sobre
Caparazón Shell, los checkouts locales `/tmp/opencode/ambxst`,
`/tmp/opencode/ryoku` y `/tmp/opencode/Ax-Less`, y documentación pública en
internet. Caparazón es **GPL-3.0**; este documento recoge ideas y patrones, no
código ni assets para copiar.

## 1. Fuentes consultadas

| Fuente | URL / ejemplar local | Licencia | Qué aporta |
|---|---|---|---|
| Ryoku (docs de theming, UI/UX y 4 estilos) | https://github.com/Ryoku-dev/ryoku/tree/main/docs · `/tmp/opencode/ryoku/docs` | GPL-3.0 | Lenguajes Lithic, Material, Adwaita y Fluent; roles de color, paleta desde wallpaper, tipografía, corte, movimiento y Ryogami |
| Ryoku (visualizador de audio de escritorio) | https://github.com/ryoku-dev/ryoku · `/tmp/opencode/ryoku/ryoku/ui` y `shell/quickshell/shell/modules/visualizer` | GPL-3.0 | 16 estilos (`SpectrumField`/`AuraField` y sus shaders), 67 ajustes por instancia, `VisualizerOptions` y el shader aura heredado de iNiR (GPL-3.0) |
| Ambxst | https://github.com/Axenide/Ambxst · `/tmp/opencode/ambxst` (1.4.2) | AGPL-3.0 | 9 presets visuales, superficies con degradado/halftone, motor de wallpapers, miniaturas y Matugen |
| Ax-Less / NothingLess | https://github.com/leriart/Ax-Less · `/tmp/opencode/Ax-Less` | AGPL-3.0 | Crossfade de dos capas, seguridad de `ready`/timeout, interpolación de vídeo y `axvideo` |
| Matugen | https://github.com/InioX/matugen · https://iniox.github.io/docs/matugen | GPL-2.0 | Paletas Material You desde imagen/color, esquemas, contraste y plantillas |
| Material 3 Expressive | https://m3.material.io/styles/shape/overview · https://m3.material.io/styles/motion/overview/how-it-works · https://developer.android.com/design | Apache-2.0 (docs/código de referencia) | Formas redondeadas y morphing, muelles espaciales/efectos, color dinámico |
| libadwaita / GNOME HIG | https://github.com/GNOME/libadwaita/blob/main/doc/styles-and-appearance.md · https://gnome.pages.gitlab.gnome.org/libadwaita/doc/1-latest/boxed-lists.html | LGPL-2.1+ / docs | Planos grises, boxed lists, relleno con tinta, un solo botón sugerido |
| Fluent 2 / WinUI 3 | https://fluent2.microsoft.design/material · https://learn.microsoft.com/en-us/windows/apps/design/style/mica | Docs Microsoft | Mica/Acrylic, esquinas 4/8, contorno de 1 px, capas y movimiento corto |
| Apple HIG (Liquid Glass) | https://developer.apple.com/design/human-interface-guidelines/materials | Docs Apple | Material de navegación, jerarquía y legibilidad sobre contenido dinámico |
| Omarchy | https://github.com/basecamp/omarchy · `docs/theming.md` | MIT | Tema como carpeta estable `current/theme/`, `colors.toml` y plantillas |
| Caelestia / end-4 | https://github.com/caelestia-dots/shell · https://github.com/end-4/dots-hyprland | GPL-3.0 | Shells Quickshell Material 3, color desde wallpaper, tokens de forma/movimiento, widgets |
| Frutiger Aero / Neo-brutalismo / Nothing OS | https://www.adobe.com/uk/express/learn/blog/what-is-frutiger-aero · https://www.nngroup.com/articles/neobrutalism · https://madegooddesigns.com/nothing-brand-guidelines | Fuentes editoriales | Gloss azul-verde y nostalgia; bordes gruesos y sombra dura; monocromo + rojo y trama de puntos |

Los presets de Ambxst revisados están en `/tmp/opencode/ambxst/assets/presets`
(Dotsquared, Frutiger Aero/Aqua, GNOME, Liquid Glass, Manga, Retro), con
`theme.json` por preset, gradientes/halftone y
`info.json` de autor. El motor observado está en
`modules/widgets/dashboard/wallpapers/{Wallpaper,VideoWallpaper,WallpapersTab}.qml`,
`modules/theme/Colors.qml` y `assets/matugen/config.toml`.

## 2. Qué aporta cada referencia

- **Ryoku**: separa dos decisiones independientes —**estilo de diseño**
  (Lithic/Material/Adwaita/Fluent) y **fuente de color** (paleta propia o la
  del wallpaper vía Matugen). El estilo decide forma, tamaño, tipografía,
  movimiento y qué rol pinta cada parte; el color no cambia al cambiar de
  estilo. Incluye contraste estándar/alto, tinte solo en Lithic con colores
  del wallpaper, y un lenguaje muy documentado de roles y accesibilidad.
- **Ambxst**: presets como carpetas de JSON por dominio; `Wallpaper.qml`
  como `PanelWindow` de fondo (`WlrLayer.Background`, transparente, sin foco),
  un `VideoWallpaper` con `MediaPlayer` + `VideoOutput` silenciado y en bucle,
  pausa en pantalla completa/modo juego, miniaturas para vídeo y Matugen
  ejecutado sobre la imagen o sobre la miniatura del vídeo.
- **Ax-Less / NothingLess**: crossfade entre dos capas con fuente propia en
  cada una, inicio solo tras señal de contenido listo, espera de asentamiento
  de 120 ms, timeout de seguridad de 3 s, zoom suave 0.97→1.0 y liberación de
  la capa saliente. La interpolación de fotogramas es opcional y pesada
  (vectores de movimiento del decodificador, shader y `axvideo`/`axprobe`).
- **Material 3 Expressive**: formas expresivas (píldoras, morphing), muelles
  para posición/tamaño y curvas para color/opacidad; un solo botón relleno por
  vista; separar por tono antes que por líneas.
- **Adwaita**: un plano gris suave, controles sin contorno (tinta al
  10/15/30 %), listas en cajas con esquinas exteriores redondeadas y filas
  interiores rectas, un único acento y menús/popovers que aparecen sin
  animación.
- **Fluent 2 / WinUI 3**: Mica (fondo opaco teñido por el wallpaper una vez,
  con fallback sólido) y Acrylic (según el sistema, solo superficies
  transitorias); en Ryoku se traduce a capas claras, contorno de 1 px, acento
  escaso, marca de selección de 3 px y duraciones 83/167/250 ms.
- **Liquid Glass, Frutiger Aero, Neo-brutalismo, Nothing OS**: referencias
  útiles para tonos y texturas, pero **ya cubiertas en gran parte** por los
  perfiles existentes de Caparazón (`liquid-glass`, `frutiger-aero/aqua`,
  `dotsquared`, `manga`, `retro`). No conviene duplicarlas; sí tomar la
  disciplina de Nothing (monocromo + un rojo) o el contraste duro de
  Neo-brutalismo como criterio de revisión.

### 2.1 Cómo aplica Ambxst sus colores (revisado para Caparazón)

- **Paleta completa:** `assets/matugen/colors.json` + `modules/theme/Colors.qml`
  exponen `background`, `surface`, `surfaceBright`, `surfaceDim`,
  `surfaceVariant`, `surfaceTint`, `over*` (`overBackground`,
  `overSurfaceVariant`, `overPrimary`, `overError`…), `*Container` y `*Fixed`.
  Con `oledMode` el fondo es `#000000`; con `lightMode` la paleta de Matugen es
  clara y `oledMode` se desactiva.
- **Derivación de superficies:** `background` es el color base; `surface` =
  `Qt.tint(background, overBackground al 10 %)` y `surfaceBright` = tint al
  20 %. Por eso `background` ≠ `surface` ≠ `surfaceBright` y los halftones que
  usan `dotColor: background` sobre `backgroundColor: surface` se ven.
- **Superficies (`config/defaults/theme.js` y `assets/presets/*/theme.json`):**
  cada preset define `srBg`, `srPopup`, `srInternalBg`, `srBarBg`, `srPane`,
  `srCommon`, `srFocus`, `srPrimary`… con `gradient` (roles o hex literales),
  `gradientType` (`linear`/`radial`/`halftone`), `opacity` (aplicada sólo al
  fondo), `border: [rol, grosor]` e `itemColor`.
- **Render (`modules/components/StyledRect.qml` y shaders):**
  - `linear`: dirección `(sin(angle), cos(angle))`; angle 0 = arriba→abajo.
  - `radial`: distancia en coordenadas normalizadas `qt_TexCoord0` (0..1),
    radio 1; centro en `gradientCenterX/Y`.
  - `halftone`: rejilla de celdas `2 × dotMax`; radio que interpola
    `dotMax → dotMin` según la proyección del gradiente; antes de `start`
    crece y después de `end` desaparece.
  - `opacity` se aplica al fondo, nunca a los hijos; el borde se pinta aparte.
- **Traslado a Caparazón:** `StyleProfiles.js` deriva esos mismos roles en
  `resolvePalette()`, los perfiles Ambxst portan sus superficies reales
  (usando `bg` para la barra cuando `srBarBg` es transparente, porque Caparazón
  pinta una sola pieza en vez de cápsulas por widget, y `bg` para el dock como
  en Ambxst), y `StyledSurface.qml` reproduce la geometría radial normalizada
  y la rejilla/radios del halftone. Caparazón mantiene su capa M3 de 17 tokens sin
  romper las plantillas de `accent-theme`.

## 3. Los cuatro estilos Lithic, Material, Adwaita y Fluent y su encaje en Caparazón

| Estilo | Color y superficies | Forma | Tipografía / movimiento | Pistas de barra y dock |
|---|---|---|---|---|
| **Lithic** | Papel/ladera tonal: `ground`, `stone1..4`, `slab`, `field`, `vein`; tinta `fg/fg2/fg3`; un acento (`sel`) y un oro (`gold`) para la única acción consecuente; minerales fijos jade/lapis/amber/jaspe. Sin sombra ni blur en el cromo | **Corte a 45°** (`CutRect`): página/menú/diálogo 14, tarjeta/fila/búsqueda 8, botón/campo/pestaña 4 (pulsado 6), chip 3 (5); sin radios redondos | Geologica (texto) + Martian Mono (datos/números); muelles grande/small, marca que se desliza, filetes cada 8 px, retícula de registro, placas con dither 1-bit Bayer 4×4 y glifos kanji tras ajuste | Barra tipo tira de instrumentos en mono con `·`, numeración cero-padded y acento en el espacio activo; dock como placa recortada con pozo de icono y borde de 1 px |
| **Material** | Roles Material 3 tal como los escribe Matugen; acentos y contenedores en pares; planos por tono | Redondeada: campo 4, tarjeta 12, grupo 16, diálogo 28, botón/búsqueda píldora (`999`); morphing de esquina en Expressive | Geologica/Martian Mono en Ryoku; muelles espaciales/efectos; hover 0.08, foco/pulsado 0.10; sin ornamentos de Lithic | Superficies limpias, elevación solo en flotantes; píldoras y controles expresivos |
| **Adwaita** | Gris suave; en claro sidebar `#EBEBED` < ventana `#FAFAFB` < tarjeta `#FFFFFF`; en oscuro vista `#1D1D20`, ventana `#222226`, sidebar `#2E2E32`, tarjeta `#343437`; acento azul `#3584E4` | Redondeada: ventana/diálogo 15, tarjeta 12, control 9, interior 6; filas internas rectas | Adwaita Sans (Ryoku usa Geologica); títulos en negrita; crossfades cortos; menús/popovers instantáneos; diálogo con ligero overshoot | Listas boxed, barra superior sobria, dock flotante, un solo botón sugerido |
| **Fluent** | Capas claras: base `#F3F3F3`, contenido `#F9F9F9`, tarjeta `#FDFDFD`; oscuro `#202020`/`#282828`/`#333333`; contorno de 1 px; acento escaso; en Windows Mica/Acrylic | Redondeada: controles 4, superficies flotantes 8; bordes que se tocan rectos | Geologica en Ryoku (Segoe UI Variable en Windows); contorno más fuerte arriba en oscuro/abajo en claro; foco de dos anillos; movimiento 83/167/250 ms `(0,0,0,1)` | Capas y contorno definen jerarquía; sombra solo bajo menús/flyouts/diálogos; selección con marca de 3 px |

**Relación con los 7 estilos de Ambxst portados**: los cuatro perfiles de
lenguaje no sustituyen a los 7 estilos de inspiración Ambxst (`dotsquared`,
`frutiger-aero`, `frutiger-aqua`, `gnome`, `liquid-glass`, `manga` y `retro`);
Ambxst Default y Caelestiax se retiraron por ser equivalentes a `caparazon`. En
total `StyleProfiles.js` mantiene **12 perfiles** con nombres visibles
`caparazon`, `dotsquared`, `frutiger-aero`, `frutiger-aqua`, `gnome`,
`liquid-glass`, `manga`, `retro`, `lithic`, `material`, `adwaita` y `fluent`
(sin prefijo «Ryoku»; `ryoku-*` solo son alias legacy de lectura). Cubren
huecos distintos:

- `lithic` aporta papel claro cálido, corte a 45°, trama fina, kanji gated y
  disciplina de acción única; no se parece a los halftone de
  Dotsquared/Manga/Retro.
- `material` aporta Material 3 Expressive con píldoras y radios amplios,
  frente al Material oscuro y sólido de `caparazon`.
- `adwaita` aporta GNOME **claro y gris suave** con listas limpias, frente a
  `gnome`, que es OLED negro puro.
- `fluent` aporta capas Mica **oscuras** con contorno de 1 px y acento cielo,
  frente a `liquid-glass`, que es cristal oscuro translúcido.

## 4. Perfiles visuales de Caparazón Shell

El catálogo vigente vive en `theme/StyleProfiles.js` (12 perfiles) y se apoya
en los levantamientos [`analysis-ambxst-shapes.md`](analysis-ambxst-shapes.md)
y [`analysis-ryoku-shapes.md`](analysis-ryoku-shapes.md). Los siete perfiles
inspirados en Ambxst (`dotsquared`, `frutiger-aero`, `frutiger-aqua`, `gnome`,
`liquid-glass`, `manga`, `retro`) trasladan las recetas reales de sus presets
(`theme.json`/`bar.json`/`dock.json`): tipos de gradiente, paradas, centros,
ángulos, halftone, opacidad, borde, `roundness`, `frameEnabled`/`frameThickness`,
`containBar`, `pillStyle` y tema de dock (`default`/`floating`/`integrated`).
`caparazon` sigue siendo la base Material 3 opaca canónica. Los cuatro lenguajes
de Ryoku (`lithic`, `material`, `adwaita`, `fluent`) separan el **lenguaje**
(geometría por parte, tipografía, sombras y recetas) de la **paleta** (fija
propia o dinámica).

Metadatos opcionales añadidos al perfil (documentados en el encabezado de
`StyleProfiles.js`; QML puede ignorarlos hasta que los consuma):
`screenCorners` (enableCorners de Ambxst), `bar.transparent` (barra de
módulos cuando `srBarBg` es transparente), `corner` (tabla de cortes/radios
por parte, 999 = píldora) y `steps` (conversión corte→radio de Ryoku).
Además, `resolveSurfaces` garantiza `itemColor` con contraste legible (≥ 3:1)
sobre las paradas efectivas de cada superficie usando sólo roles de la paleta.

| Perfil | Paleta | Forma / geometría | Superficies, textura y sombra | Tipografía | Barra / dock |
|---|---|---|---|---|---|
| `caparazon` | Dinámica M3 | `round` 16; labio clásico | Sólido opaco; `focus`/`internalbg` = `surfaceContainerHighest`; sombra `.30/.45/0/2` | Noto Sans Display 13 | `lip`, `default`, arriba / dock clásico |
| `dotsquared` | Dinámica (`material`) | `round` 0; cuñas off | Halftone real de Dotsquared (`dotMin 2,04`, `srBg/srPopup/srInternalBg/srCommon/srFocus`), `rail/pane` lineales; sombra dura `.5/0/1/1` | Terminus 11 | `pill` squished de módulos, sin frame / `floating` izquierda margen 4 |
| `frutiger-aero` | Fija propia (`AERO_COLORS`) | `round` 16; cuñas on | Radial azul-verde `srBg/srPopup/srInternalBg` al 80 % desde `(0.5,0)`, `srPane` 70 %, `srCommon` lineal, `srPrimary` radial; sombra `.25/1/0/0` | Roboto Condensed 14 | `pill` de módulos (sin frame) / `floating` abajo margen 4 |
| `frutiger-aqua` | Fija propia (`AQUA_COLORS`) | `round` 16; cuñas on | Franja radial `srBarBg` al 81 % centro `(0.524,0)`, lineales/radiales de Aqua con borde `#4DA1DA` 2 px en widgets, `srPrimary` radial; sombra off | Roboto Condensed 14 | `pill` abajo, franja visible / `integrated` |
| `gnome` | Fija OLED (`GNOME_COLORS`) | `round` 16; cuñas on | Sólidos de una parada del preset; `srPopup` borde `surfaceBright` 2 px; sombra `.5/1/0/0` | Roboto Condensed 14 | `contained`, `frame` T=0 (ancho completo), `contain` / `floating` abajo margen 4 |
| `liquid-glass` | Dinámica (`oled`) | `round` 14; cuñas on | Radiales/lineales reales con opacidad y centros desplazados (`srBg` al 30 % en `(0.401,0.399)`, `srPrimary` al 50 % en `(0.601,0.603)`, `srPrimaryFocus` al 70 %); sombra `.5/1/0/0` | Roboto Condensed 14 | `pill` de módulos (containBar sin frame) / `floating` abajo margen 4 |
| `manga` | Fija cómic (`MANGA_COLORS`) | `round` 16; cuñas on | Todo halftone según preset (fondo, popup, foco, primarios); sin borde de superficie; marco de 8 px | Roboto Condensed 14 | `contained` con `frame` T=8 sin contener / `default` abajo |
| `retro` | Fija papel (`RETRO_COLORS`) | `round` 0; cuñas off | Halftone en `srBg/srPopup/srBarBg/srCommon/srFocus`, lineales en `srPane/srPrimary`; borde 1 px; sombra dura `.5/0/1/1` | Terminus 12 | `contained` abajo, `frame` T=4, borde `surfaceTint` / `integrated` inicio |
| `lithic` | Fija propia papel/tinta/oro | `cut`, `roundness` 0, `chamfer` 8; `corner` 3/4/8/14 por parte | Dither halftone fino (≤1.3 px), sólidos y un pane lineal; hairline `vein` 1 px; `shadows` cero (papel plano) | Noto Sans Display 14 (respaldo de Geologica + Martian Mono) | `contained` sin marco, borde 1 / `floating` abajo margen 8 |
| `material` | Dinámica M3 Expressive | `round` 24 (respaldo); `corner` 4/8/12/16/28/999 y `steps` M3 | Todo sólido tonal sobre `surfaceContainer*`, sin bordes ni gradientes; sombra suave `.30/.55/0/2` sólo en flotantes | Noto Sans Display 14 + Roboto Mono | `pill` sin borde ni sombra / `floating` abajo margen 6 |
| `adwaita` | Fija clara libadwaita | `round` 12; `corner` controles 9, tarjetas 12, menús 15, `pane` 0, chips/slider píldora; `steps` 6/9/12/18 | Sólidos grises/blancos (`#FAFAFB`/`#EBEBED`/`#FFFFFF`), borde tenue `outlineVariant` 1 px, sombra `.20/.55/0/2` | Noto Sans Display 15 | `contained` sin marco, borde 1 / `floating` abajo margen 6 |
| `fluent` | Fija Mica oscura WinUI | `round` 8; `corner` controles/tarjetas 4, menús/paneles 8, píldora sólo switch/slider; `steps` 4/8 | Capas Mica sólidas (`#1B1B1B`/`#202020`/`#2B2B2B`/`#333333`), contorno `outlineVariant` 1 px, sombra `.28/.75/0/4` en flotantes | Noto Sans Display 14 | `contained` sin marco, borde 1 / `floating` abajo margen 8 |

Notas de implementación:

- Evitar copiar archivos de Ryoku o instalar fuentes nuevas sin licencia
  verificada: se usan `Noto Sans Display`, `Roboto Condensed` y `Noto Sans
  Mono`/`Roboto Mono` como respaldo de Geologica/Martian Mono/Segoe UI.
- `Theme.radius*` sigue siendo un único `roundness`; `corner` y `steps` ya
  describen la jerarquía por parte de Ryoku y quedan a la espera de que
  `StyledSurface`/`Theme` añadan `part`/`radiusFor(part)` para consumirlas.
- Queda pendiente integrar en QML los nuevos metadatos opcionales
  (`screenCorners`, `bar.transparent`, `corner`, `steps`), el dock `integrated`
  dentro de la barra y el contorno doble de Fluent; los perfiles ya los
  declaran para esa integración. No añadir perfiles extra de Neo-brutalismo o
  Nothing: `dotsquared`, `manga` y `retro` ya ocupan ese territorio.

## 5. Motor de wallpapers animados y extracción de color

### Lecciones aprovechables

- **Ambxst**: escaneo de imágenes/GIF/vídeos; miniaturas cacheadas para la
  galería y para Matugen (en vídeo, la miniatura es la fuente de color); una
  superficie de fondo por monitor; reproducción silenciada en bucle; pausa en
  pantalla completa/modo juego; Matugen con `--source-color-index 0`,
  `-t scheme-tonal-spot` y `-m light|dark`, más una ejecución con config
  propia; `colors.json` observado con recarga en caliente.
- **Ax-Less/NothingLess**: dos capas alternas, cada una con **su propia
  fuente**; la nueva se carga en la capa inactiva mientras la actual sigue
  visible; el intercambio espera `ready` + 120 ms de asentamiento y tiene
  timeout de 3 s; la entrada solapada usa `OutCubic` con zoom 0.97→1.0
  `OutBack` sobre la capa vieja, que permanece opaca debajo para no mostrar
  hueco oscuro (duración ≈ `animDuration * 4/3`); al terminar se vacía la
  fuente de la capa saliente. La interpolación (x2–x5) usa vectores de
  movimiento del decodificador y un helper Go/FFmpeg; es un extra pesado, no
  un requisito.
- **Ryoku/Ryogami**: prioridad workspace > pantalla > todas > defecto; la
  vista previa no confirma ni cambia paleta; los vídeos publican póster antes
  de reproducir y mantienen como máximo un reproductor por salida; animación
  desactivada con movimiento reducido; se liberan capturas en reposo. En
  color: modo oscuro/claro/automático/sol, contraste estándar/alto, tinte
  bajo/medio solo en Lithic con colores del wallpaper; en Lithic el wallpaper
  solo tiñe tono/croma (no cambia la escalera de luminosidad), y un wallpaper
  casi neutro cae a la paleta firma.
- **Matugen**: una paleta desde imagen o color, esquema configurable y
  plantillas; Caparazón ya lo usa vía `accent-theme` y `MatugenPalette.qml`, con
  archivos `~/.cache/caparazon/colors*.json` observados con `FileView`.

### Implementación actual en Caparazón

Caparazón reimplementa de forma original el patrón de dos capas de Ax-Less (sin
copiar su QML) en dos motores QML que nunca conviven en la misma sesión: la
capa de Quickshell (`WallpaperLayer.qml`, también activa en Plasma) y el
plugin de Plasma 6
`integration/kde/plasma/wallpapers/org.caparazon.shell.wallpaper/` (que en Caparazón
queda transparente y el motor activo es `WallpaperLayer.qml`). Cada capa tiene
su propia fuente y su renderer: `Image` para imagen fija, `AnimatedImage` para
GIF y el elemento `Video` de QtMultimedia silenciado y en bucle para vídeo en
la capa de la shell (el plugin usa `MediaPlayer` + `VideoOutput` para GIF y
vídeo, como Ax-Less). La nueva carga oculta mientras la actual sigue a
opacidad 1; se espera `Ready` más 120 ms de asentamiento. El timeout de
seguridad de 3 s no revela una capa sin fotograma: si el GIF/vídeo sigue
cargando se rearma la espera y un temporizador de limpieza sustituye la capa
vieja cuando la nueva ya pinta, sin hueco negro. La transición es solapada:
la capa nueva entra encima con opacidad `OutCubic` y zoom 0.97→1.0 `OutBack`
mientras la vieja sigue opaca y congelada debajo, con duración de fase
`transitionMs × 4/3` y 300 ms por defecto (`animDuration` de Ax-Less).
Al terminar se vacía la fuente de la capa saliente. Evita doble
decodificación: se congela la frontal mientras carga otro medio animado, no
se destruyen las capas al ocultarse la superficie (sólo se pausa) y con varios
monitores sólo la pantalla principal anima de forma continua (el resto queda
en el primer fotograma). `WallpaperLayer.qml` usa el namespace `notification`
para no colapsar en el Overview de KWin (y evita `desktop` por 525792). Los
cambios rápidos encolan el último destino y un archivo fallido no bloquea.
`WallpaperLogic.js` y `WallpaperCore.js` concentran las reglas puras y los
tests con node.

La selección de la shell se sincroniza con Plasma mediante
`caparazon-kde-wallpaper`, que llama a
`org.kde.PlasmaShell.evaluateScript` para aplicar el plugin Caparazón (o
`org.kde.image` como respaldo) en todos los escritorios. No se porta la
interpolación de fotogramas ni `axvideo`: sigue siendo un extra pesado y no
un requisito de las transiciones.

### Recomendaciones para Caparazón (Plasma/KWin/SteamOS, sin dependencias pesadas)

1. **Reutilizar la tubería existente de color**: el motor de wallpapers debe
   ser solo la fuente; la extracción sigue en `caparazon-wm`/`accent-theme` +
   Matugen, con publicación atómica (`staging -> rename`) y selección de
   archivo según `ThemeStyle.style`. QML no escribe archivos ni habla con
   Matugen directamente.
2. **Fuente de extracción**: para imágenes, el archivo; para vídeos/GIF, un
   póster cacheado en `~/.cache/caparazon/wallpapers/` (clave por ruta + mtime/
   tamaño o hash). Extraer con debounce (300–500 ms), descartar resultados
   obsoletos si cambia la selección y conservar la última paleta válida ante
   errores o imágenes casi neutras.
3. **Opciones de tema**: exponer `dark|light|auto|sun` (auto por luminancia del
   wallpaper, sol por hora) y contraste estándar/alto. Mantener la elección
   independiente del perfil: los perfiles con `colors` fijos (Lithic,
   Adwaita, Fluent) no deben verse afectados por el wallpaper; los dinámicos
   (Material y los actuales basados en paleta) sí. Valorar un tinte bajo/medio
   solo para perfiles de escalera fija si se implementa el teñido OKLCH.
4. **Visualización en Plasma**: para el fondo real, un **plugin QML de
   wallpaper de Plasma** instalado en usuario (`~/.local/share/plasma/wallpapers/`)
   es la vía más compatible con KWin/SteamOS: no requiere root, conserva
   iconos/escritorio de Plasma y no pelea por el orden de capas. Alternativa
   dentro de Quickshell (`PanelWindow` en `WlrLayer.Background`/`Bottom`, como
   hace `DesktopVisualizer`): válida para niri o modo shell, pero en Plasma
   verificar que no tape iconos ni compita con el containment; usar
   `exclusionMode: Ignore`, `focusable: false`, `mask` 0×0 y no montar ambas
   superficies a la vez.
5. **Reproducción**: imágenes con `Image` asíncrono y `PreserveAspectCrop`;
   vídeo/GIF con `MediaPlayer` + `VideoOutput` (silenciado, bucle) si el
   runtime trae QtMultimedia; ante códec no soportado o error, dejar el póster
   estático. Un reproductor por salida; pausar al suspender/bloquear o con la
   sesión inactiva y, si se puede detectar con los servicios existentes, en
   pantalla completa/modo juego. Evitar decodificar vídeo en la rejilla de
   miniaturas.
6. **Transiciones**: implementar el patrón de dos capas de Ax-Less con fuente
   propia por capa, `contentReady`/timeout 3 s y asentamiento ~120 ms; zoom
   0.97→1.0 y duración derivada de `Theme.dur`; limpiar la capa saliente.
   Con movimiento reducido o modo juego, corte directo. No portar el shader de
   interpolación ni `axvideo` salvo que se compruebe rendimiento y necesidad:
   añade Go/FFmpeg/libav y complejidad a SteamOS.
7. **Miniaturas y caché**: JPEG/PNG pequeños por hash en
   `~/.cache/caparazon/wallpapers/thumbs/`; generarlos una vez (FFmpeg si está
   disponible o póster de QtMultimedia) y cargarlos de forma perezosa. Limpiar
   huérfanos. Guardar selección/estado en
   `~/.config/caparazon/wallpaper.json` (ruta real de
   `theme/WallpaperSettings.qml`) mediante el CLI. Las **carpetas de fondos no
   tienen rutas por defecto**: el usuario las añade/quita desde `WallpaperPanel`
   (selector nativo `kdialog`/`zenity`) y se persisten en `folders` dentro de
   `wallpaper.json`; no reintroducir `~/Pictures/Wallpapers` ni similares.
8. **Legibilidad sobre fondo animado**: las superficies de Caparazón son opacas,
   así que barra/dock/menús no deben depender de blur para leerse; si algún
   texto flota directamente sobre el wallpaper, aplicar contraste/velo según
   la luminancia de la zona (patrón `Ink.legible` de Ryoku) o mantenerlo sobre
   una superficie del tema. No usar blur de pantalla completa por fotograma.
9. **Multi-monitor**: una instancia por pantalla con su propio wallpaper y
   póster; la paleta se extrae solo de la pantalla principal para no competir
   entre monitores. En Plasma delegar la colocación en el plugin; en
   Quickshell usar `Variants { model: Quickshell.screens }`, nunca
   `screens[0]` fijo.

## 6. Licencias y límites

- Caparazón Shell es **GPL-3.0**; Ambxst y Ax-Less/NothingLess son
  **AGPL-3.0**; Ryoku es **GPL-3.0**; Matugen es **GPL-2.0**. Con la excepción
  del port del visualizador explicado en el punto siguiente, este documento
  solo recoge ideas y cifras de diseño; **no se copia código, shaders, QML,
  presets, fuentes, iconos ni wallpapers literales** de esos proyectos.
- **Excepción GPL-compatible: visualizador de audio de Ryoku.** Por encargo
  expreso se portó a Caparazón el visualizador de escritorio de Ryoku (GPL-3.0),
  incluidos sus shaders `spectrum.frag`/`aura.frag` con sus `.qsb`; el shader
  `aura` procede a su vez del visualizador orgánico de bordes de iNiR
  (GPL-3.0). La procedencia archivo a archivo, los cambios (paleta desde
  `Theme`, `VisualizerFeed` con el sampler de cava de Caparazón, UI en español y
  ajustes `viz*` en `MusicSettings`) y los límites están en
  [`visualizer-ryoku.md`](visualizer-ryoku.md). Caparazón sigue siendo GPL-3.0,
  conserva los avisos de licencia/crédito y no usa iconos, fuentes ni assets
  no relacionados de Ryoku.
- Cualquier implementación nueva fuera de ese port debe ser original, con
  assets propios o de licencia compatible, y mantener los créditos/`NOTICE`
  cuando corresponda. Las marcas y logos ajenos (Ambxst, Ryoku, Nothing) no se
  usan como marca de Caparazón.
- Antes de añadir una fuente o asset externo, verificar su licencia y su
  inclusión en el instalador; si no, usar las fuentes ya disponibles en
  Caparazón. No se requieren paquetes nuevos del sistema ni permisos de root.

# Visualizador de audio: port de Ryoku a Caparazón

Caparazón Shell y Ryoku son **GPL-3.0**. El visualizador de fondo de Caparazón
(`modules/music/visualizer/`, `modules/music/DesktopVisualizer.qml`,
`modules/music/MusicSettings.qml` y la tarjeta Configs → Visualizador de
audio) es una adaptación del visualizador de escritorio de **Ryoku**
(https://github.com/ryoku-dev/ryoku, GPL-3.0), con su shader `aura` a su vez
portado del visualizador orgánico de bordes de **iNiR** (GPL-3.0). Se conserva
la licencia GPL-3.0 y se deja constancia de la procedencia en los encabezados
de los archivos adaptados. No se copiaron iconos, fuentes ni otros assets de
Ryoku. El contexto de referencias de estilo está en
[`docs/style-references.md`](style-references.md).

## Procedencia archivo a archivo

| Ryoku (`/tmp/opencode/ryoku/ryoku/`) | Caparazón (`modules/music/visualizer/`) | Cambios |
|---|---|---|
| `ui/SpectrumField.qml` | `SpectrumField.qml` | Comentarios en español; mismos 15 estilos SDF y caja/margen de bloom/giro/inclinación. |
| `ui/shaders/spectrum.frag` y `.qsb` | `shaders/spectrum.frag` y `.qsb` | Copiados tal cual (shader autocontenido). |
| `ui/AuraField.qml` | `AuraField.qml` | Colores por defecto pasan de hex fijos a tokens `Theme.m3Primary/m3Tertiary/m3Secondary`. |
| `ui/shaders/aura.frag` y `.qsb` | `shaders/aura.frag` y `.qsb` | Copiados tal cual (port de iNiR, GPL-3.0). |
| `ui/lib/spectrum.js` | `lib/spectrum.js` | Añade `levelsFromBytes` y `clamp01`; resto igual. |
| `ui/lib/place.js` | `lib/place.js` | Igual (matriz de giro/inclinación/perspectiva). |
| `ui/lib/aura.js` | `lib/aura.js` | Igual (perfiles, 12 sectores, contraste, seguimiento). |
| `shell/.../visualizer/VisualizerView.qml` | `VisualizerView.qml` | Fuente de audio `VisualizerFeed`; paleta desde `Theme` y colores personalizados; sin `Scheme`/wallpaper lighting. |
| `.../visualizer/Motion.qml` | `VisualizerMotion.qml` | Sin singletons `Config`/`Spectrum`/`Waveform`/`Performance`: entradas `sourceLevels`, `sourceSounding`, `sourceWaveform`, `sourceWaveSounding`, `sourceWaveReady`, `fps`, `adaptive`. `line` usa la onda real de `wave.json` y conserva la traza sintética como respaldo. |
| `.../visualizer/AuraMotion.qml` | `VisualizerAuraMotion.qml` | Igual que Motion para el campo `aura`; entrada de audio compartida. |
| `.../visualizer/Singletons/VizItem.qml` | `VizItem.qml` | Defaults de color con tokens de `Theme`; mismos defaults numéricos y alias. |
| `.../desktop/options/VisualizerOptions.qml` | tarjeta `visualizerCard` de `modules/secondmenu/ShellConfigPanel.qml` | Todos los controles con textos en español, tokens de Caparazón y tarjeta propia a ancho completo dentro del Flickable único del panel; el compacto Vinilo/Cassette queda en la tarjeta Música. |
| `ui/Singletons/VizStyles.qml` | `lib/viz.js` (`styles`) | Catálogo de los 16 estilos traducido al español y reglas de aplicabilidad puras; sin `Canvas`/`CanvasRenderingContext2D` de Ryoku. |
| `shell/plugin/wavecapture.cpp` + `Singletons/Waveform.qml` | `VisualizerFeed.qml` + `backend/cmd/caparazon-spectrumfeed/wave.go` | Captura de monitor con `pactl` + `pw-record` (o `parec`) como subcomando Go `--wave`; publica `wave.json` con 220 muestras y sólo vive mientras el estilo `line` la pide. |
| — | `VisualizerFeed.qml`, `lib/color.js`, `VizHexField.qml` | Nuevos, originales de Caparazón: lector de `waves.json`/`wave.json`, matemática de color pura y campo hex sin `QtQuick.Controls`. |

`spectrum.frag.qsb` y `aura.frag.qsb` se copiaron ya compilados desde Ryoku.
Si se edita un `.frag`, se recompila con el `qsb` de Qt 6:

```sh
/usr/lib/qt6/bin/qsb --qt6 modules/music/visualizer/shaders/spectrum.frag \
    -o modules/music/visualizer/shaders/spectrum.frag.qsb
/usr/lib/qt6/bin/qsb --qt6 modules/music/visualizer/shaders/aura.frag \
    -o modules/music/visualizer/shaders/aura.frag.qsb
```

## Qué se conserva sin recortes

### Los 16 estilos

`bars`, `split`, `dots`, `segments`, `wave`, `ribbon`, `curtain`, `line`,
`helix`, `sparks`, `frame`, `radial`, `orb`, `spiral`, `petals` y `aura`.
`SpectrumField` pinta los 15 primeros en un solo pase (`spectrum.frag.qsb`) y
`AuraField` pinta `aura` en un pase de pantalla completa (`aura.frag.qsb`).

- `frame` y `aura` usan toda la pantalla.
- `curtain` cuelga de la caja; con `grow` `down` y la caja pegada al borde
  superior cuelga de ese borde, sin franja artificial.
- `radial`, `orb`, `spiral` y `petals` se centran en la caja y toman el radio
  del lado menor; `spin` gira el anillo.
- Los bordes polares `petals` admiten 4 bandas; el resto tienen mínimo 16 y
  todos llegan a 128.
- `aura` acepta los cuatro bordes (`top`, `right`, `bottom`, `left`) por
  separado, `join` auto/separado, `flow` horario/antihorario y sus 4
  materiales, 4 formas, 7 efectos, 4 modos de color y 6 perfiles.

### Caja, giro, inclinación, reflejo y margen

`DesktopVisualizer` se instancia una vez por pantalla (`Variants` sobre
`Quickshell.screens`, `screen: modelData`) y cada ventana es un `PanelWindow`
de **pantalla completa** (`anchors top/left/right/bottom`, `implicitWidth/
Height` del `screen` real); la caja x/y/w/h se normaliza por monitor, así que
el visualizador se acomoda en cualquier resolución.
`color: "transparent"`, `WlrLayer.Bottom`, `exclusiveZone: -2`,
`focusable: false`, `keyboardFocus: None` y `mask` de 0×0. Ya no existe la
franja del 25 % (`heightFraction`): nada de lo que pintan los 16 estilos se
recorta por una superficie más pequeña que el monitor.

`SpectrumField` construye el pase como **caja + margen**:

- `boxX/boxY/boxW/boxH` en fracciones del monitor (`x/y/w/h` en la config).
- `margin = ceil(glowPx * 3.5 + 2)` cuando hay bloom; el pase mide
  `bw + 2*margin` por `bh + 2*margin` y se centra en la caja.
- `pad = margin` entra al shader, que trabaja en píxeles de la caja.
- `reflectPx` reserva dentro de la caja el reflejo de `grow: up`, y
  `maxLen = acrossFull - reflectPx` evita que las barras invadan su reflejo.
- El giro (`angle`, -180..180) y la inclinación (`tiltX`/`tiltY`, -35..35)
  se aplican con `PlaceMath.boxMatrix` sobre el pase centrado en la caja;
  `coverRect` calcula la huella girada.
- La colocación se normaliza con `Viz.fitBox`: tamaño 4–100 % de ancho y
  3–100 % de alto, centro acotado con una tolerancia de asomo (`overhang` 0,5
  de la propia huella girada, como Ryoku) para que un giro no saque la caja
  de sitio. Los botones Centro, Cuadrado, Ancho completo, Arriba, Medio y
  Abajo aplican las mismas presets de Ryoku.

### Ajustes por instancia

Todos los ajustes de `SpectrumField`/`VizItem` y de
`VisualizerOptions`/`AuraField` están en `MusicSettings` (prefijo `viz` en
QML/JSON para no chocar con propiedades de `Item`) y en `VizItem` con los
nombres canónicos de Ryoku:

- **Look**: `style`.
- **Place**: `x`, `y`, `w`, `h`, `angle` (`-180..180`), presets y caja.
- **Color**: `color` y `color2` (`#rrggbb`), `gradient`; sin color fijo manda
  la paleta del tema de Caparazón. `VizItem` normaliza también directamente
  `#rgb`/mayúsculas (no depende sólo de `MusicSettings`) y “Seguir la paleta
  del tema” limpia las cuatro paradas personalizadas (`color`, `color2`,
  `auraColor2` y `auraColor3`), no sólo la base.
- **Playback**: `idleWave`, `fps` (30/45/60) y `adaptive`.
- **Shape**: `shape` (`rounded`/`flat`), `bars` (4..128; mínimo 4 en `petals`
  y 16 en el resto), `thickness`, `segments` (3..24), `grow`
  (`up`/`down`/`center`/`left`/`right`), `spin` (-30..30), `reflection`
  (0..0,3), `bloom` (0..1), `mirror`, `peaks`, `flip`, `gain` (0,5..2),
  `smoothing` (0..1), `tiltX`/`tiltY` (-35..35) y “Level lean” (nivelar).
- **Field (`aura`)**: `auraEdges`, `auraDepth`, `auraSpan`, `auraTaper`,
  `auraCornerRadius`, `auraJoin`, `auraCornerBlend`, `auraFlow`,
  `auraMaterial`, `auraShape`, `auraEffect`, `auraEffectStrength`,
  `auraColorMode`, `auraColorSpeed`, `auraColor2`, `auraColor3`,
  `auraOpacity`, `auraBodyOpacity`, `auraCrestStrength`, `auraGlow`,
  `auraGlowSpread`, `auraAudioRange`, `auraThickness`, `auraDetail`,
  `auraBassDrive`, `auraTrebleDrive`, `auraTransient`, `auraBeatGlow`,
  `auraCompression`, `auraMotionSpeed`, `auraIdleMotion`, `auraAttack`,
  `auraRelease`, `auraProfile`, `auraAccent`, `auraSensitivity`.

Las filas que no aplican a un estilo se **ocultan** como en Ryoku:
`shape` según `vizShapeSet` (sólo donde el shader usa el radio de esquina;
fuera quedan discos, orbe y espiral), `thickness` según
`Viz.thicknessApplies` (incluye puntos y el anillo del orbe, que sí lo
consumen), `bloom` según `vizBloomSet`, `segments` sólo en `segments`, `grow`
según `vizGrowSet`, `spin` sólo en polares, `reflection` sólo con `grow: up`
y nunca en `split` (ya es simétrico), `peaks` sólo donde el shader dibuja
topes (`bars`, `split`, `segments`, `frame`), `bands` se oculta en `aura`, y
todo el bloque Campo aparece sólo en `aura`. En `aura` se oculta además la
sección de Colocación y el degradado/segundo color (la tríada usa `color`,
`Campo 2` y `Campo 3`); en `frame` se oculta la Colocación porque el marco
ocupa siempre todo el borde, y `Espejo` no aplica a `aura`/`frame`. El control
de `auraDepth` (“Alcance”) va en píxeles reales 24..600 (Ryoku tenía ahí un
deslizador 0..1 con valor por defecto 180; se corrige para que sea usable).

Los valores antiguos de `music-panel.json` siguen funcionando: `waves` se lee
como `wave`, `solid` como `bars` y `circle` como `orb`; las claves históricas
`compact`, `visualizer`, `desktopVisualizer` y `desktopVisualizerStyle` se
mantienen. Por defecto el estilo es `bars`, `idleWave` está activo y los
ajustes se escriben atómicamente con `FileView.writeAdapter()` (los cambios de
deslizador se agrupan 120 ms).

### Paleta de Caparazón

Ryoku teñía el espectro con la paleta del wallpaper (`Scheme.qml`/`Ink`). En
Caparazón la paleta dinámica ya llega por `Theme`, así que:

- sin color personalizado: rampa de 8 paradas de `Theme.m3Primary` a
  `Theme.m3Tertiary`, y tríada `m3Primary`/`m3Tertiary`/`m3Secondary` en aura;
- un solo color fijado: `lib/color.js` camina de más oscuro a más claro sin
  salirse del tono (equivalente a `Qt.lighter`/`darker`, pero en JS puro para
  no usar colores ajenos a `Theme.*` en QML);
- gradiente: de `color` a `color2` en 8 paradas;
- tríada aura: `color`, `auraColor2`, `auraColor3` si las tres son válidas;
  si sólo hay `color` se deriva la tríada del tono.

La UI usa `StyledSurface`, `Theme.*`, `SettingSlider`, `SettingSwitch`,
`DropdownChoice`, `SegmentedChoice` y `VizHexField` (sin
`QtQuick.Controls` ni hex fijos en QML; los `#rrggbb` personalizados sólo
viajan como datos de configuración).

### Audio, silencio y rendimiento

- `VisualizerFeed` reutiliza el sampler compartido de Caparazón
  (`theme/SpectrumFeed.qml` + `caparazon-spectrumfeed`, cava a 128
  bandas y 30 fps en `~/.cache/caparazon/waves.json`) y normaliza los bytes a
  0..1. El sampler sólo corre mientras hay clientes; el modo compacto y Marea
  no cambian. El cava real se instala en usuario (`packaging/user-cava.sh`,
  `~/.local/opt/cava` + `~/.local/bin/cava`, respaldo del shim en
  `cava.shim`) y el shim ASCII se lleva a la misma escala 0..255 y
  normalización que el FIFO real; requisitos y verificación en
  [`docs/cava.md`](cava.md).
- `idleWave` (activo por defecto, como Ryoku) mantiene una onda mínima en
  silencio; `VisualizerMotion`/`VisualizerAuraMotion` la asientan y paran su
  Timer cuando ya está quieta. Con `idleWave` apagado el visualizador se
  desvanece al silencio (`fade`), sin depender de MPRIS: se visualiza
  cualquier audio que oiga cava.
- `fps` 30/45/60 mueve el Timer de movimiento; el governor `adaptive` baja a
  30/24 fps si el frame tarda más de lo pedido de forma sostenida (mismas
  histéresis y permanencia de Ryoku).
- El `line` usa la forma de onda real del monitor: `caparazon-spectrumfeed --wave`
  resuelve el monitor del sink predeterminado con `pactl`, graba PCM s16 mono
  a 48 kHz con `pw-record` (o `parec` si falta) y publica `wave.json` con 220
  muestras por frame a 60 fps, marca de tiempo y `silent`. `VisualizerFeed`
  enciende ese proceso sólo mientras el estilo `line` está activo y
  `VisualizerMotion` normaliza contra un pico que decae y centra en 0.5. Si
  `pactl`/`pw-record` no están disponibles o la captura aún no está fresca,
  se conserva la traza sintética con bandas de cava como respaldo para que la
  línea nunca quede vacía.
- Calibración de geometría y estado: `grow: center` usa medio recorrido en
  barras/discos/segmentos (antes el shader los recortaba contra la caja);
  `reflectPx` se anula en `frame` y estilos ya centrados; `fitBox` recorta a
  mínimo una caja 0/negativa en vez de convertirla en 100 %; `place.js`,
  `color.js`, `aura.js` y los uniformes del shader sanean NaN/Infinity y
  evitan divisiones por cero en cualquier relación de aspecto, incluida una
  pantalla vertical. El Timer de movimiento nunca usa `dt` negativo y, al
  cambiar el número de bandas con la onda de reposo ya asentada, reinicia el
  asentado para regenerar la onda en vez de dejar el lienzo vacío; con
  `idleWave` apagado el fundido llega a cero antes de parar.

## Límites conocidos

- **Configuración compartida entre pantallas**: `shell.qml` crea una
  instancia de `DesktopVisualizer` por monitor (`Variants` sobre
  `Quickshell.screens`) y cada una normaliza su propio `VizItem`/motor a
  partir del mismo objeto de configuración, sin compartir estado mutable; el
  sampler se comparte por referencia en `SpectrumFeed` (`clients`) y cada
  ventana libera al destruirse. No hay perfiles de ajustes distintos por
  monitor ni el gestor de instancias extras/editor con grip de Ryoku: la caja
  se normaliza al tamaño de cada pantalla, pero los ajustes son los mismos
  para todas.
- **Sin muestreo de luminancia del wallpaper**: la paleta sigue a `Theme`
  (que ya puede venir de Matugen) y a los colores fijados; no lee un mapa de
  luminancia del fondo para re-iluminar cada parada.
- **Sin congelado por juego/pantalla completa**: no existe el singleton
  `Performance` de Ryoku; queda el governor adaptativo.
- **fps de análisis**: cava sigue publicando a 30 fps porque el sampler es
  compartido con el modo compacto y Marea; 45/60 fps afectan al suavizado y
  a los efectos del visualizador, no a la tasa de análisis de cava.
- `pulseStrength` del shader aura queda fijo en 0,9 como en Ryoku (no es un
  ajuste expuesto en `VisualizerOptions`).

## Pruebas

- `tests/test_visualizer_ryoku_math.py`: ejecuta con node `spectrum.js`,
  `place.js`, `aura.js`, `color.js` y `viz.js` (16 estilos, alias, límites,
  caja y bordes).
- `tests/test_visualizer_qml_contract.py`: contrato estático de todos los
  estilos/ajustes en `MusicSettings`/`VizItem`/`VisualizerView`/panel,
  shaders, pantalla completa sin recortes, audio compartido, idle/fps y
  ausencia de singletons de Ryoku, hex fijos o `QtQuick.Controls`.
- `tests/test_visualizer_waveform.py`: prueba de extremo a extremo del
  subcomando Go `caparazon-spectrumfeed --wave` con `pactl`/`pw-record` falsos
  (220 muestras finitas y frescas en `wave.json`) y contrato estático del
  cableado de `line` en `VisualizerFeed`/`VisualizerView`/`VisualizerMotion`.
- `tests/test_desktop_visualizer.py`: contrato del fondo, de la tarjeta
  Configs → Visualizador de audio y de las instancias por pantalla.
- `tests/test_visualizer_calibration.py`: simulación con node de los 16
  estilos con `levelsFromBytes` real y silencio, matemática de
  `fitBox`/`place.js`/`color.js`/`aura.js` en ratios verticales y cajas
  0,04..1, saneo de NaN/Infinity, visibilidad de controles que no aplican y
  estado por pantalla/sampler compartido.

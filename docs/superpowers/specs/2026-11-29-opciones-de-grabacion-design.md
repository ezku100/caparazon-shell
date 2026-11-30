# Opciones de grabación — diseño

Fecha: 2026-11-29
Estado: implementado (2026-11-29)

## Objetivo

El apartado **Grabación** de Configs rápidas deja de ser sólo un botón: la tile
gana un chevron que despliega las opciones de captura al estilo de GPU Screen
Recorder — resolución, FPS, cursor, códec y audio. Las opciones se guardan y se
aplican en la siguiente grabación.

Contexto verificado: **GPU Screen Recorder 7.0.0 (Flatpak
`com.dec05eba.gpu_screen_recorder`) ya está instalado** y el CLI ya lo usa, pero
con valores fijos: `-w <monitor> -f 60 -o <archivo> -a default_output`. Hoy no
se puede cambiar nada: siempre 60 fps, resolución nativa, códec por defecto.

## Decisiones de UX

- La tile **Grabación** de la rejilla (5 filas de 2) gana un chevron a la
  derecha, como el de los sliders de audio: rota 180° al abrir. El clic en el
  cuerpo de la tile sigue siendo grabar/parar; el chevron sólo abre y cierra
  las opciones.
- El bloque se despliega **debajo de la rejilla de tiles**, a ancho completo: en
  una rejilla de dos columnas un bloque inline no cabe. Sale un rótulo
  "Opciones de grabación" y las filas.
- Las filas reutilizan los componentes que ya hay: `SegmentedChoice` para las
  opciones con lista y `ToggleRow` para el cursor (sí/no). Ningún componente
  nuevo.
- El bloque se lee al abrir el panel (una llamada al CLI) y cada cambio se
  guarda al instante (otra llamada). No hay botón de "aplicar": el efecto se ve
  en la siguiente grabación.
- Si GPU Screen Recorder no está instalado (Flatpak ausente), el bloque sale
  con las opciones atenuadas y sin respuesta, como las demás cápsulas sin
  backend.

### Valores

| Opción | Valores | Por defecto |
|---|---|---|
| Resolución | Nativa / 1080p / 720p | Nativa |
| FPS | 30 / 60 | 60 |
| Cursor | Sí / No | Sí |
| Códec | h264 / hevc / vp9 / av1 | h264 |
| Audio | Sistema / Micrófono / Sin audio | Sistema |

Los por defecto reproducen el comportamiento actual (60 fps, nativa, cursor
sí, salida por defecto).

## Decisiones del backend

- El CLI es la fuente de verdad, igual que con la luz nocturna:
  - `caparazon-wm record settings` → JSON con las opciones actuales.
  - `caparazon-wm record set <clave> <valor>` → valida y guarda una.
- El JSON de configuración vive en `~/.config/caparazon/record.json`. El estado
  de la grabación en curso sigue en `~/.cache/caparazon/record.json`: config y
  ejecución no se mezclan.
- `record start` lee el JSON y arma el comando de GPU Screen Recorder:

  | Opción | Flag |
  |---|---|
  | Resolución | `-s 1920x1080` / `-s 1280x720`; nativa = sin `-s` |
  | FPS | `-f 30` / `-f 60` |
  | Cursor | `-cursor yes` / `-cursor no` |
  | Códec | `-k h264` / `-k hevc` / `-k vp9` / `-k av1` |
  | Audio | `-a default_output` / `-a default_input`; sin audio = sin `-a` |

- El CLI valida: sólo claves conocidas y valores dentro del conjunto permitido.
  Un valor inválido se rechaza con error y no se guarda.

## Alternativas consideradas

1. **El CLI guarda y aplica, opciones en la tile** (elegida). Un solo dueño
   del estado, el mismo patrón que la luz nocturna, testeable en Python, y las
   opciones valen para cualquier vía de grabación (no sólo el panel).
2. **El panel lo pasa todo al CLI al grabar.** Menos cambios en el CLI, pero
   dos dueños del estado, validación duplicada y opciones que no sirven fuera
   del panel.
3. **Categoría "Grabación" aparte en el menú.** Sitio de sobra y todo a la
   vista, pero saca al usuario de Configs rápidas para algo de uso puntual.

## Archivos

- `integration/bin/caparazon-wm.py`: `record settings`, `record set`, y aplicar
  las opciones al comando de GPU Screen Recorder.
- `modules/secondmenu/QuickTile.qml`: soporte de chevron (tile expandible) sin
  cambiar el comportamiento del resto de tiles.
- `modules/secondmenu/QuickSettingsPanel.qml`: bloque de opciones, lectura y
  guardado.
- `tests/test_caparazon_wm.py`: opciones, validación y comando final.
- `tests/test_quick_settings_qml.py`: contratos del bloque y del chevron.

## Pruebas

- Python (con `flatpak` simulado): `record settings` devuelve el JSON;
  `record set` valida y guarda; `record start` arma el comando con
  `-s`/`-f`/`-cursor`/`-k`/`-a` según las opciones; un valor inválido no se
  guarda.
- QML: la tile de grabación tiene chevron; el bloque existe con las cinco
  filas; el panel llama al CLI para leer y para guardar.

## Fuera de alcance

- Modo de captura (pantalla/ventana/región/portal), calidad de compresión,
  carpeta de destino y búfer de replay: caben como filas nuevas más adelante,
  pero no en esta versión.
- Cambiar las opciones con una grabación ya en marcha: se aplican al siguiente
  inicio.
- La ventana de ajustes de la propia aplicación de GPU Screen Recorder.

## Estado (2026-11-29)

Implementado en cinco commits (`6328c1c`, `b127d0f`, `0a248ff`, `6d1dbbc` y el
de este estado). 964 tests en verde.

### El CLI manda sobre las opciones

`caparazon-wm record settings` devuelve el JSON y `caparazon-wm record set
<clave> <valor>` valida y guarda. La configuración vive en
`~/.config/caparazon/record.json`; el estado de la grabación en curso sigue en
`~/.cache/caparazon/record.json`.

Lo que se decidió al implementar y no estaba en el diseño:

- **Las opciones que no valen caen al valor por defecto.** Un JSON roto, una
  clave desconocida o un valor fuera del conjunto no rompen nada: la CLI los
  ignora y sigue con los valores por defecto. Un `record set` con un valor
  inválido no se guarda (código de salida 2).
- **`available` es "hay flatpak"**, no "está la app instalada": es la misma
  comprobación que hacía `record start`, y el bloque del panel se atenúa con
  ella. Si el Flatpak estuviera pero la app no, el error sale por el stderr del
  CLI, que el panel ya enseña.
- **El bloque sin grabador se atenúa con un envoltorio**, no tocando
  `SegmentedChoice` (componente compartido con la categoría Shell): un `Item`
  a `opacity: 0.5` con un `MouseArea` que se traga los clics.

### La tile

`QuickTile` admite chevron (`expandable`, `expanded`, `chevronSource` y la
señal `toggled`). El `MouseArea` del chevron va **después** del del cuerpo, así
que el chevron despliega las opciones sin disparar la grabación. Las demás
tiles no cambian de aspecto: sin `expandable` no se dibuja chevron ni cambia el
margen del texto.

### Lo que falta

Las opciones que se dejaron fuera (modo de captura, calidad, carpeta de
destino y búfer de replay) caben como filas nuevas: el bloque es una `Column`
y el CLI acepta un flag más por opción.

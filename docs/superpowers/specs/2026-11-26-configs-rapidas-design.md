# Configs rápidas — diseño

Fecha: 2026-11-26
Estado: aprobado por el usuario (sigue el resto mientras revisa el OSD del monitor)

## Objetivo

Añadir al segundo menú de Caparazón Shell una categoría nueva, **Configs rápidas**,
como primera del raíl. Se abre con un botón de engranaje en la barra, justo antes
del botón de apagado. El panel reúne, con estética de quick settings de Android:

- cabecera con avatar, nombre, hora y fecha;
- sliders de volumen (0–150 %), micrófono (0–100 %) y brillo (0–100 %);
- tiles de WiFi, Bluetooth, perfil de energía, mantener despierto, no molestar,
  modo avión, captura de pantalla, grabación de pantalla y sesión.

El botón de sesión del panel abre el menú de energía existente.

## Decisiones de UX

- La categoría se llama `rapidas`, etiqueta **Configs rápidas**, icono
  `preferences-system`, y va antes de `calendario`.
- El engranaje de la barra usa el mismo patrón visual que `PowerButton.qml`
  (círculo de 26 px, icono tintado, hover) y se añade también a la barra vertical.
- El panel usa un `Flickable` porque el contenido puede superar el alto de la
  tarjeta (550 px máx.). Los tiles van en dos columnas.
- **Sliders**: cada slider es una tarjeta (`Theme.chip`) con una fila de
  cabecera (icono + etiqueta + porcentaje) y la barra debajo. La barra tiene
  12 px de alto, el relleno en `Theme.m3Primary`, el tramo de exceso en
  `Qt.darker(Theme.m3Primary, 1.6)`, un asa circular de 16 px y una marca del
  100 % en `Theme.text`. **La etiqueta es obligatoria** en cada slider
  ("Volumen", "Micrófono", "Brillo"): sin ella no se sabe qué controla.
- El porcentaje de cada slider se mide sobre su `normalMaximum` (100 %), no
  sobre el máximo absoluto: el volumen marca 100 % a 1.0 aunque admita 150 %,
  y el tramo 100–150 % es el de exceso.
- **Arrastre**: el asa sigue al puntero con un valor local (`dragging` /
  `dragValue`) y sin animación mientras el puntero está abajo. El panel
  ignora las lecturas anteriores a la última escritura: el brillo tarda
  cientos de ms y, si no, la lectura vieja tira del asa hacia atrás al soltar.
  El hotspot de silenciar del icono sólo cubre la fila del título, para no
  robar el inicio de arrastre en el extremo izquierdo de la barra.
- Slider de micrófono: solo si hay fuente por defecto; el icono silencia.
- Slider de brillo: si el backend no puede leer o escribir, se desactiva con
  subtítulo "No disponible". No se finge que funciona. El estado "no disponible"
  se recalcula en cada lectura, así que un rechazo de escritura no lo deja
  pegado.
- Tiles: activo = fondo `Theme.m3Primary` + texto `Theme.m3OnPrimary`;
  inactivo = `Theme.chip` + `Theme.text`; subtítulo `Theme.textDim`.
- Los tiles de radio (WiFi, Bluetooth) **siempre visibles**: si la máquina no
  tiene radio o adaptador, se muestran deshabilitados con "No disponible" en
  lugar de desaparecer, para que el conjunto de controles sea estable.
- El tile de **sesión** va dentro de la rejilla, con el mismo tamaño que los
  demás (no ocupa una fila completa).
- El tile de energía queda completamente coloreado (`Theme.m3Primary` +
  `Theme.m3OnPrimary`) cuando el perfil es `performance`, no sólo cuando está
  inactivo.
- La hora se muestra en **12 h** (`hh:mm AP`).
- "No molestar" oculta el `NotificationChip` de la barra, pero el historial
  sigue guardándose.
- "Modo avión" apaga WiFi y Bluetooth; se considera activo cuando ambos están
  apagados. Si no hay radios, el tile se muestra deshabilitado.
- "Mantener despierto" usa el protocolo Wayland `IdleInhibitor` de Quickshell
  sobre una ventana auxiliar de 1×1 px, para que siga activo con el panel
  cerrado y funcione en KDE y niri.
- Hay un menú secundario por monitor, así que hay un panel por monitor: sólo
  el panel **en pantalla activa** consulta y sondea (`property bool active`),
  para no duplicar procesos ni lecturas.


## Backends

### Volumen y micrófono

`Pipewire.defaultAudioSink` / `Pipewire.defaultAudioSource` (Quickshell).
Volumen 0–1.5 en el altavoz; 0–1 en el micrófono. Silencio al pulsar el icono.
Sin CLI.

> El porcentaje mostrado usa `value / normalMaximum` con `normalMaximum = 1`:
> el valor real de Quickshell (`1.0`) es el 100 %, no el 67 % que salía al
> dividir por el máximo absoluto (1.5).

### WiFi y Bluetooth

`Networking.wifiEnabled` y `Bluetooth.defaultAdapter.enabled` (Quickshell).
Los tiles están siempre visibles; si no hay dispositivo/adaptador se muestran
deshabilitados con "No disponible". El subtítulo de WiFi muestra la red
conectada; el de Bluetooth, el número de dispositivos conectados.


### Perfil de energía

Se reutiliza `caparazon-wm power-profile` (JSON `{profile, choices, backend}`).
El tile cicla por `choices` y refresca a los 250 ms, igual que
`modules/bar/PowerProfile.qml`. Si `choices` está vacío, el tile se oculta.

### Brillo

Nuevo subcomando `caparazon-wm brightness`:

- lectura: JSON `{available, value, max, percent, display, backend, error}`;
- escritura: `caparazon-wm brightness --set <0-100>`.

Backend: `ddcutil` sobre el primer display válido (`ddcutil detect`), VCP 0x10.
Si `ddcutil` no está o no hay display válido, `available: false`. La escritura
verifica el valor leído; si el monitor lo ignora, devuelve error y el panel
revierte el slider.

> Estado actual: el Xiaomi P27FBA-RAGL ya tiene DDC/CI activo en su OSD y
> responde a las escrituras (`caparazon-wm brightness --set 70` → rc 0 y
> readback 70). El DP2VGA no soporta DDC/CI.
>
> El panel recalcula "disponible" en cada lectura, así que un rechazo puntual
> de escritura no deja el slider pegado en "No disponible".

### Captura de pantalla

Nuevo subcomando `caparazon-wm screenshot`:

- KDE: `spectacle -b -n -f -o <ruta>`.
- niri: `niri msg action screenshot-screen`; la ruta la fija
  `screenshot-path` en la config de niri.
- Destino: `xdg-user-dir PICTURES` (fallback `~/Pictures`) + `Capturas`.
- Nombre: `Captura from %Y-%m-%d %H-%M-%S.png`.
- Crea el directorio antes de capturar.

### Grabación de pantalla

Nuevo subcomando `caparazon-wm record start|stop|status`:

- GPU Screen Recorder Flatpak:
  `flatpak run --command=gpu-screen-recorder com.dec05eba.gpu_screen_recorder`.
- Captura: `-w <salida-activa>` (p. ej. `HDMI-A-1`), con fallback a
  `-w portal` si la captura directa falla.
- Audio: `-a default_output`.
- Destino: `xdg-user-dir VIDEOS` (fallback `~/Videos`) + `Grabaciones`.
- Nombre: `Grabación from %Y-%m-%d %H-%M-%S.mp4`.
- `start`: `Popen` en sesión nueva, estado en
  `~/.cache/caparazon/record.json` (`pid`, `pgid`, `path`, `started`).
- `stop`: `SIGINT` al grupo de procesos para que GPU Screen Recorder cierre el
  MP4; espera y limpia el estado.
- `status`: comprueba que el PID sigue vivo; limpia el estado huérfano.

### Sesión

El tile de sesión emite `powerRequested`; `SecondMenu` lo propaga a `Bar`, que
llama a `bar.openPowerMenu()`. El menú de energía existente hace el resto.

## Archivos

- `modules/secondmenu/QuickSettingsPanel.qml` (nuevo)
- `modules/secondmenu/QuickSlider.qml` (nuevo)
- `modules/secondmenu/QuickTile.qml` (nuevo)
- `modules/bar/QuickSettingsButton.qml` (nuevo)
- `modules/bar/Bar.qml` (engranaje, DND, keep awake, señales)
- `modules/bar/NotificationChip.qml` (supresión por DND)
- `modules/bar/BarIcons.js` (`quickSettingsNames`)
- `modules/secondmenu/SecondMenu.qml` (categoría y panel)
- `shell.qml` (estado DND/keep awake y ventana 1×1 con `IdleInhibitor`)
- `integration/bin/caparazon-wm.py` (`brightness`, `screenshot`, `record`)
- `integration/niri/config.kdl` (`screenshot-path`)
- tests: `tests/test_caparazon_wm.py`, `tests/test_shell_qml_cli.py`,
  `tests/test_bar_icon_wiring.py`, `tests/test_install_compositor_agnostic.py`

## Pruebas

- Unitarias del CLI con `run`/`Popen`/`shutil.which`/`detect_compositor`
  simulados: lectura y escritura de brillo, rutas y comandos de captura,
  ciclo de vida de grabación.
- Estáticas de QML: la categoría existe y es la primera, el engranaje abre
  `rapidas`, el panel usa el CLI y no `qdbus6`/`org.kde`, DND suprime el chip.
- Contrato del panel: etiqueta obligatoria en cada slider, porcentaje sobre
  `normalMaximum`, tiles de radio siempre visibles, tile de sesión en la
  rejilla, energía coloreada en `performance`, hora en 12 h, brillo sin flag
  pegado y consultas sólo desde el panel activo.
- Config de niri: `screenshot-path` apunta a `Capturas`.
- `uv run pytest -q` completo y arranque real de la shell.

## Fuera de alcance

- Overlay de atenuación por software para el brillo: solo si el OSD no permite
  habilitar DDC/CI y el usuario lo pide.
- Indicador de grabación en la barra (se muestra dentro del panel).
- Captura de ventana concreta o región; se captura la pantalla completa.

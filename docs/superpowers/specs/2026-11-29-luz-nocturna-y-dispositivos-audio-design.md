# Luz nocturna y dispositivos de audio — diseño

Fecha: 2026-11-29
Estado: propuesto (pendiente de aprobación del usuario)

## Objetivo

Dos añadidos a **Configs rápidas**:

1. **Luz nocturna**: tile con encendido/apagado y tres niveles de calidez.
2. **Submenú de dispositivos de audio**: en los sliders de Volumen y Micrófono,
   un chevron a la derecha despliega la lista de dispositivos para cambiar la
   salida o la entrada por defecto.

## Decisiones de UX

- **Luz nocturna** es un tile más de la rejilla (pasa de 9 a 10 tiles: 5 filas
  exactas). Un clic cicla `Apagada → Suave (4000 K) → Media (3500 K) →
  Fuerte (3000 K) → Apagada`. Subtítulo con el nivel actual. Activo = fondo
  `Theme.m3Primary`.
- Menos kelvin = más cálido. "Suave" es el menos intrusivo (4000 K) y "Fuerte"
  el más cálido (3000 K).
- **Audio**: cada slider de audio tiene un chevron a la derecha (junto al
  porcentaje) que rota 180° al abrir. El icono sigue silenciando y la barra
  sigue arrastrándose: nada cambia de comportamiento.
- La lista se despliega **inline** dentro del panel (no popup: el panel vive en
  un `Flickable` y un popup se recortaría). Cada fila muestra la descripción
  del dispositivo y un check en el activo. Al elegir, se aplica y se cierra.
- Sólo se listan nodos de audio reales: se excluyen `.monitor`, streams y
  cualquier nodo que no sea `AudioSink`/`AudioSource`. Orden: activo primero,
  luego por descripción.
- Abrir la lista de salida cierra la de entrada y viceversa.

## Backend — luz nocturna

La sesión actual es **niri** (verificado: `XDG_CURRENT_DESKTOP=niri`), que
soporta `zwlr_gamma_control_v1`, pero no trae cliente. Quickshell 0.3.2 no
tiene control de gamma nativo. Se añade `caparazon-wm nightlight` al CLI:

- Sin argumentos (`caparazon-wm nightlight`) → JSON `{available, enabled,
  level, temperature, backend, error}`.
- `--level soft|medium|strong` → enciende en ese nivel.
- `--off` → apaga.

### niri

Motor: `wlsunset` (paquete del repo PikaOS; **lo instala el usuario**:
`sudo apt install wlsunset`, porque `sudo` pide contraseña).

`wlsunset` exige `-T > -t` (comprobado en su binario: "high temp must be higher
than low temp"), así que la temperatura constante se consigue con
`-T <temp+1> -t <temp>` y horario manual (`-S 06:00 -s 18:00`), sin depender de
la ubicación. La diferencia de 1 K es imperceptible.

- `--level`: si hay un proceso previo vivo, `SIGTERM`; luego `Popen` en sesión
  nueva (`setsid`) y estado en `~/.cache/caparazon/nightlight.json`
  (`pid`, `level`, `temperature`, `backend: "wlsunset"`).
- `--off`: `SIGTERM` al pid y limpieza del estado. Al morir el cliente, niri
  restaura la gamma original.
- `status`: si el pid no vive, limpia el estado huérfano y devuelve apagado.
- Si `wlsunset` no está en `PATH`: `available: false`, `error` explicativo.

### KDE

No se puede activar por DBus: `org.kde.KWin.NightLight` sólo expone
`preview`/`stopPreview`/`inhibit` y propiedades de lectura (verificado en
`/usr/share/dbus-1/interfaces/org.kde.KWin.NightLight.xml`). Se usa la config
de KWin, como manda AGENTS.md:

- `--level`: guarda los valores previos de `[NightColor]` en el estado y escribe
  con `kwriteconfig6 --file kwinrc --group NightColor --key Active true --key
  Mode 3 --key NightTemperature <temp>`, luego `qdbus6 org.kde.KWin /KWin
  reconfigure`.
- `--off`: restaura los valores previos (o `Active false` si no hay registro) y
  reconfigura.
- `status`: lee `[NightColor]` con `kreadconfig6` y deduce el nivel de la
  temperatura.

> Esta rama **no se puede probar en esta sesión** (KWin no está corriendo).
> Queda escrita y cubierta por tests unitarios con comandos simulados, pero sin
> verificación en vivo.

## Backend — audio

Puro QML con `Quickshell.Services.Pipewire` (verificado en los `qmltypes`
instalados):

- `Pipewire.nodes` (modelo de `PwNode`): `name`, `description`, `isStream`,
  `type` (flags). `PwNodeType.AudioSink`/`AudioSource` son combinaciones
  (`Audio|Sink` = 17, `Audio|Source` = 9): el filtro compara los bits sueltos
  `Audio` + `Sink`/`Source` (verificado en vivo: con `& 17` entraban los dos
  dispositivos en las dos listas).
- `Pipewire.defaultAudioSink` / `defaultAudioSource` (lectura, el activo).
- `Pipewire.preferredDefaultAudioSink` / `preferredDefaultAudioSource`
  (**escritura**) → cambiar el dispositivo por defecto.

El activo se compara por `name` (no por identidad de objeto, que puede cambiar
al recargar el modelo).

## Archivos

- `integration/bin/caparazon-wm.py` (`nightlight`)
- `modules/secondmenu/QuickSettingsPanel.qml` (tile de luz nocturna, chevrons y
  listas de dispositivos)
- `modules/secondmenu/QuickSlider.qml` (chevron, `expandable`, `expanded`)
- `modules/secondmenu/AudioDeviceMenu.qml` (nuevo: filas de dispositivos)
- `modules/icons/BarIcons.js` (`nightLightNames()`)
- tests: `tests/test_caparazon_wm.py`, `tests/test_quick_settings_qml.py`

## Pruebas

- CLI: lectura sin argumentos (JSON), `--level` con argumentos exactos de `wlsunset`
  (`-T temp+1 -t temp`), `--off` mata y limpia, pid muerto limpia el estado,
  rama KDE (`kwriteconfig6` + `reconfigure` + restauración), `available: false`
  sin binario.
- QML: el tile cicla 4 estados (3 niveles + apagado), el chevron existe en los
  sliders de audio y no en el de brillo, la lista filtra `.monitor` y streams,
  el check marca el activo, elegir escribe `preferredDefaultAudioSink/Source`,
  los iconos se resuelven por nombre de tema.
- `uv run pytest -q` completo y arranque real de la shell.

## Fuera de alcance

- Programación automática por hora/ubicación de la luz nocturna (wlsunset la
  soporta; el tile sólo expone niveles manuales).
- Cambiar el dispositivo de un stream concreto (sólo el default global).
- Volumen por dispositivo.

## Estado (2026-11-29)

### Requisito operativo: el CLI del panel es la copia instalada

El QML invoca `caparazon-wm` **del `PATH`** (`~/.local/bin/caparazon-wm`), no el
script del repo. Si se cambia `integration/bin/caparazon-wm.py` sin reinstalar,
el panel sigue hablando con la copia vieja: con una copia del 26 de noviembre
(sin el comando `nightlight`) el tile se quedaba en "No disponible" y el clic
no hacía nada, **sin error visible** (el `Process` no recogía `stderr`).

- Tras tocar el CLI hay que reinstalarlo: `install.sh` (o su paso equivalente,
  `install -m755 integration/bin/caparazon-wm.py ~/.local/bin/caparazon-wm`).
- El panel ya muestra en la línea de estado lo que el CLI responda por
  `stderr`, así que un CLI obsoleto se ve en vez de fallar en silencio.

### La luz se apagaba sola: `wlsunset` vivía en el cgroup de la shell

Aplicar desde el panel lanzaba `wlsunset` como hijo del servicio de la shell.
Al reiniciar ese servicio, systemd limpia su cgroup y **se lleva el proceso
por delante**: la luz se apagaba sola (y el estado quedaba "Apagada").

- Ahora `wlsunset` se lanza en **su propia unidad transitoria**
  (`systemd-run --user --unit=caparazon-nightlight-… --collect`), así que
  sobrevive a los reinicios de la shell.
- El pid se lo pregunta el gestor (`MainPID` de la unidad): no se puede pedir
  al propio proceso con `$$` porque systemd expande los `$` de la línea de
  comandos (el pidfile quedaba con `"$"` y el CLI caía al respaldo).
- Si `systemd-run` no está, sigue el respaldo con `Popen` (el proceso vive en
  el cgroup de quien lo lanza y morirá al reiniciar la shell).

### El estado no se pierde

- La escritura del estado es **atómica** (fichero temporal + `os.replace`): el
  sondeo del panel nunca lee un JSON a medias.
- El sondeo **no borra** el estado cuando el proceso ya no vive: antes podía
  pisar la escritura de un "apply" en curso. Se informa "apagado" y el
  fichero se conserva.

### `wlsunset` en niri

- niri sólo implementa `zwlr_gamma_control_manager_v1`. `wlsunset` prueba
  primero `wlr-gamma-control-unstable-v1` (que niri no trae) y avisa
  `gamma control of output N failed`: es ruido, **no** un fallo; después usa
  `zwlr` y sí aplica (`setting temperature on output '44' to 4001 K`).
- `-T` es la temperatura **alta** (de día) y `-t` la **baja** (de noche); con
  `-T <temp+1> -t <temp>` la temperatura es constante todo el día.

- `wlsunset` ya está instalado en el equipo: verificado en vivo `soft` (4000 K),
  `medium` (3500 K) y `--off` (proceso muerto y gamma restaurada).
- `defaultAudioSource` está a `null` en este PipeWire (no hay fuente por
  defecto): el menú del micrófono no marca ninguna fila hasta que se elige una,
  y elegirla escribe `preferredDefaultAudioSource`.

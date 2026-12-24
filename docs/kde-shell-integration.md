# Integración entre KDE Plasma 6 y Caparazón Shell

Fecha de la foto: **2026-12-24**. Host analizado: **SteamOS inmutable** con
**Plasma 6.7.3 / KWin 6.7.3 / KF6**, sesión Wayland de usuario (`deck`).
El análisis se hizo en modo solo lectura sobre el host
(`flatpak-spawn --host bash -lc '…'`) y sobre el árbol de trabajo de
`caparazon-shell`; no se ejecutaron herramientas que cambien configuración, no se
lanzó la shell ni aplicaciones gráficas y no se hizo commit. La instantánea
coincide con cambios concurrentes de otros agentes en el árbol; antes de tocar
un archivo concreto, comprobar el estado actual.

> **Línea en curso, no duplicada aquí:** la sincronización del fondo elegido
> en la shell hacia el wallpaper de KDE mediante un plugin QML de Plasma
> (`org.caparazon.shell.wallpaper`) y transiciones al estilo Ax-Less la está
> implementando otro agente en paralelo. En este documento se trata como una
> línea en curso y se razona sobre cómo encaja en el mapa sin repetir esa
> implementación.

---

> **Nota de migración (backend Go):** el backend Python de este análisis
> (`caparazon-wm.py`, `caparazon-cli.py`, `kde-theme-sync.py`,
> `kde-wallpaper-sync.py`, `wallpaper.py`, `deps.py`, `state_store.py`,
> `gcal.py`, `clipboard-watch.py`, `spectrumfeed.py`, `lyrics.py`) se ha
> sustituido por comandos Go en `backend/cmd/` que delegan al máximo en KDE
> (KWin D-Bus, KConfig, PowerDevil, KScreen, KGlobalAccel, Spectacle,
> kscreen-doctor, powerprofilesctl/steamosctl, plasma-apply-*). Las secciones
> históricas de este documento conservan los nombres antiguos como registro
> del análisis; el estado actual está en `docs/kde-theme.md`,
> `integration/kde/README.md` y el código de `backend/`.

## 1. Resumen ejecutivo y criterios de evaluación

### 1.1 Hallazgos principales

1. **KDE ya resuelve la base del escritorio y no debe duplicarse.** En este
   host KWin, plasmashell, PowerDevil, kded6, KGlobalAccel, KScreen, KRunner,
   KnightTime y los portales XDG están activos. La sesión plasma sigue viva
   incluso cuando la barra, el dock, las notificaciones y los menús los pinta
   Caparazón Shell.
2. **La integración actual ya es amplia y funciona en lo esencial, pero tiene
   huecos concretos:**
   - Caparazón Shell es el dueño de `org.freedesktop.Notifications` en este host
     (verificado: propietario `quickshell`, servidor `quickshell` 1.2;
     `plasmashell` no lo posee). El historial, el sonido de notificación y
     «No molestar» son de la shell.
   - El puente KWin `ezkudesktops` está cargado (`isScriptLoaded=true`), su
     daemon corre y publica `occupied`, `perOutput`, `focusedScreen` y
     `windows`; **pero `caparazon-wm workspaces` solo lee
     `VirtualDesktopManager` y devuelve `occupied=[]`, `perOutput={}` y
     `focusedScreen=""`**. La barra no marca escritorios ocupados en KDE
     aunque el dato ya exista en el puente.
   - El tema KDE propio (`Caparazón` + `CaparazónLight` + `CaparazónPerla`, temas
     Plasma/Aurorae y esquemas `.colors`) está instalado y activo en el host.
     `caparazon-kde-theme --sync` regenera sus recursos desde la paleta de la
     shell, pero **no se invoca automáticamente** al cambiar de paleta.
   - El acento de KDE llega a la shell mediante el servicio externo de usuario
     `accent-theme` (lee `kdeglobals [General] AccentColor` y regenera
     `~/.cache/caparazon/colors*.json`). En el host el log muestra
     `paleta generada desde kde con #6f4f9e`.
   - `caparazon-wm icon-theme` en KDE **no lee `kdeglobals [Icons] Theme`**:
     devuelve el valor de niri o el fallback `Papirus-Dark`. En este host
     coincide por casualidad porque el tema KDE también es `Papirus-Dark`.
   - `IconThemeWatcher` reinicia la shell también cuando cambia **solo el tema
     de cursor** (`[cursor] theme`), aunque el cursor lo gobierna KWin y no
     requiere reiniciar Quickshell.
   - El menú de sesión usa el CLI solo para cerrar sesión; bloquear,
     suspender, apagar y reiniciar salen directamente de QML con
     `loginctl`/`systemctl`. KDE expone equivalentes D-Bus
     (`org.kde.screensaver`, `SuspendSession`, `org.kde.Shutdown`) que
     respetan el flujo de sesión de KDE y permiten completar el contrato
     «QML solo habla con el CLI».
   - El brillo escribe sysfs directamente. En el host la lectura sysfs da
     `amdgpu_bl0` al 100 % mientras KDE (`ScreenBrightness`/PowerDevil)
     informa 4904/10000; conviene una única fuente de verdad en Plasma y
     mantener sysfs/DDC como respaldo.
   - La luz nocturna lee/escribe `kwinrc [NightColor]` con
     `kreadconfig6`/`kwriteconfig6 --notify`, mientras KWin expone por D-Bus
     el estado vivo (`enabled`, `running`, `targetTemperature`, `daylight`,
     `inhibited`) y métodos `inhibit`/`preview` pero **no** setters de
     activación/temperatura. El manejo actual puede pisar un modo
     programado del usuario.
   - El puente KWin de ventanas no publica un booleano `fullscreen`; la
     detección de pantalla completa se hace comparando geometría en
     `ScreenCorners.qml` (y podría reutilizarse para pausar vídeo/Ken Burns
     del fondo y ahorrar batería en SteamOS).
3. **Lo que no conviene hacer:** no portar el panel/dock/applets de Plasma,
   Klipper, KRunner/Baloo, PIM/calendario de KDE, el bloqueo/PAM ni los
   efectos de KWin; no abrir una segunda vía de notificaciones; no mantener
   dos renderizadores de fondo en Plasma una vez consolidado el plugin en
   curso; no hablar D-Bus desde QML ni escribir configuración de KDE desde
   QML.
4. **Quick wins priorizados (detalle y criterios en §6):**
   - P1: rellenar `workspaces_state_kwin` con el estado del puente
     `ezkudesktops` (ocupación, foco por pantalla).
   - P1: `caparazon-wm icon-theme` consciente de KDE (`kdeglobals`).
   - P1: dejar de reiniciar la shell por cambios de cursor; conservar el
     reinicio solo para iconos.
   - P1: pasar todas las acciones de `PowerMenu` por `caparazon-wm` usando
     D-Bus de KDE con fallback niri/loginctl/systemctl.
   - P1: backend KDE de brillo (`org.kde.ScreenBrightness`/PowerDevil) con
     fallback sysfs/DDC y validación de banderas antes de escribir.
   - P1/P2: publicar `fullscreen` desde el script KWin y usarlo para pausar
     fondos animados y afinar smart-hide; leer el estado vivo de NightLight
     por D-Bus; `caparazon dnd` + atajo global; sincronización automática
     `caparazon-kde-theme --sync` por unidad `systemd.path` (sin `--apply`).

### 1.2 Criterios de evaluación

Toda propuesta de este documento se evalúa con estos criterios, en este
orden:

| Criterio | Qué exige | Cómo se comprueba |
| --- | --- | --- |
| **Utilidad real** | Resuelve un problema visible en SteamOS/ROG Ally (ocupación de escritorios, sesión, brillo, luz nocturna, fondo, notificaciones) o elimina deuda de arquitectura. | Escenario de usuario concreto y archivo/API identificados. |
| **Bajo consumo** | Sin daemons ni pollers nuevos si basta un evento, D-Bus o `systemd.path`; no duplicar decodificación de vídeo/fondo, watchers de portapapeles ni procesos de notificaciones; no consultar D-Bus cada segundo si no cambia. | Número de procesos, frecuencia de sondeo, señales/eventos usados. |
| **SteamOS inmutable y XDG** | Solo `~/.local`, `~/.config/caparazon`, `~/.cache/caparazon` o `$XDG_DATA_HOME`; sin `sudo`, `/usr`, `/etc`, `/opt`; sin gestores de paquetes del host. | `grep` de comandos prohibidos y pruebas con `XDG_*` temporales. |
| **Acoplamiento mínimo y regla QML** | El QML no llama D-Bus, KWin, KConfig ni niri directamente; usa `caparazon-wm`/`caparazon`, servicios de Quickshell o `Process` atómico. KDE se consulta desde el CLI/script/servicio. | Tests de contrato (`test_compositor_port.py`, etc.) y revisión de QML. |
| **No duplicar KDE** | KDE conserva compositor, sesión, bloqueo/PAM, PowerDevil/UPower, KScreen, KGlobalAccel, KWin scripts/efectos, KConfig/KPackage y el tema global. La shell solo consume o publica lo que le corresponde. | Mapa de dueños de §5. |
| **Reversibilidad y pruebas** | Debe haber fallback para niri/otros y poder probarse sin levantar Plasmashell ni Quickshell: fixtures, binarios falsos (`qdbus6`, `busctl`, `kreadconfig6`), `tmp_path`. | `pytest` puro + harness `node` cuando aplique; QA visual manual del usuario. |

Prioridades usadas en las tablas:

- **P0** — dueño único/conflicto o contrato arquitectónico; resolver o dejar
  explícitamente acordado antes de añadir más integración.
- **P1** — alto valor de usuario o deuda clara, esfuerzo bajo/medio, bajo
  riesgo; candidato inmediato.
- **P2** — mejora útil pero opcional, mayor esfuerzo o depende de P1.

Esfuerzo: **S** (unas pocas líneas/pruebas), **M** (CLI + QML + pruebas),
**L** (varios módulos o validación visual amplia).

---

## 2. Inventario verificado de lo que KDE expone en Plasma 6.7.3

### 2.1 Contexto de sesión del host

- `plasmashell --version` → `plasmashell 6.7.3`;
  `kwin_wayland --version` → `kwin 6.7.3`.
- Procesos activos: `startplasma-wayland`, `kwin_wayland_wrapper`,
  `kwin_wayland`, `plasmashell --no-respawn`, `org_kde_powerdevil`,
  `kded6` y el servicio de usuario `caparazon-shell.service`
  (`quickshell -p ~/.config/quickshell/caparazon`).
- Entorno del proceso de la shell: `XDG_CURRENT_DESKTOP=KDE`,
  `KDE_FULL_SESSION=true`, `QT_QPA_PLATFORMTHEME=kde`,
  `QT_STYLE_OVERRIDE=kvantum`, `QT_SCALE_FACTOR=1.25`.
- `loginctl show-session` → `Type=wayland`, `Desktop=KDE`.
- `org.freedesktop.Notifications` pertenece a **quickshell** (no a
  plasmashell). `GetServerInformation` devuelve `quickshell`/`quickshell`
  versión de especificación `1.2`; `GetCapabilities` →
  `body, actions, icon-static`.
- Aplicaciones de bandeja como KDE Connect, Spectacle y reproductores MPRIS
  se publican por los estándares que la shell ya consume
  (`org.kde.StatusNotifierWatcher`, `org.mpris.MediaPlayer2.*`).

### 2.2 D-Bus y servicios de compositor/escritorio

| Servicio / objeto | Miembros reales verificados | Acceso y estado en el host | Uso actual en Caparazón |
| --- | --- | --- | --- |
| `org.kde.KWin` `/KWin` | métodos `activeOutputName`, `currentDesktop`, `setCurrentDesktop(int)`, `nextDesktop`, `previousDesktop`, `showDesktop(bool)`, `reconfigure`, `queryWindowInfo`, `getWindowInfo(QString)`, `killWindow`; propiedad `showingDesktop`; señales `reloadConfig`, `showingDesktopChanged` | Lectura y escritura expuestas; `activeOutputName` → `DP-2`, `currentDesktop` → `1`. Caparazón solo invoca `activeOutputName` y `setCurrentDesktop`. `queryWindowInfo`/`getWindowInfo` no se usaron (no se verificó su semántica interactiva). | `caparazon-wm active-output` y `workspace-switch`. |
| `org.kde.KWin` `/VirtualDesktopManager` | propiedades `count`, `current` (rw), `rows` (rw), `desktops` `a(iss)`; métodos `createDesktop`, `removeDesktop`, `setDesktopName`; señales `desktopCreated/Removed/DataChanged`, `currentChanged`, `countChanged` | Lectura usada con `busctl --json=short`; host: 4 escritorios (`kwinrc [Desktops] Number=4`, `Rows=1`). `current` es escribible por D-Bus; `setCurrentDesktop` de `/KWin` también funciona. | `workspaces_state_kwin` y `watch-workspaces` (`dbus-monitor`). |
| `org.kde.KWin` `/Scripting` | `isScriptLoaded`, `loadScript`, `loadDeclarativeScript`, `start`, `unloadScript` | Lectura/escritura de scripts de usuario; host: `isScriptLoaded ezkudesktops=true`. | `ezku-desktops-bootstrap.sh` carga `ezkudesktops`; `caparazon-wm window-action` usa `KWinWindowAction.js`. |
| `org.kde.KWin` `/Layouts` (`org.kde.KeyboardLayouts`) | `getLayout`, `getLayoutsList`, `setLayout(uint)`, `switchToNextLayout`, `switchToPreviousLayout`; señales `layoutChanged`, `layoutListChanged` | Lectura verificada (`getLayout` → `0`); distribución actual no usada por Caparazón. En Plasma la categoría «Niri configs» está oculta y `keyboard-layout` del CLI escribe/configura niri. | No usado en KWin. |
| `org.kde.KWin` `/Effects` y `/Compositor` | `/Effects`: `activeEffects`, `loadedEffects`, `listOfEffects`, `isEffectSupported`, `loadEffect`, `unloadEffect`, `toggleEffect`, `reconfigureEffect`; `/Compositor`: `active`, `compositingType`, `supportedOpenGLPlatformInterfaces` | Host: `activeEffects = ["blur"]`; entre los 30 cargados están `blur`, `fullscreen`, `dimscreen`, `overview`, `windowview`, `scale`, `slide`, `highlightwindow`, `screensaver`. Solo lectura recomendada para la shell. | Lectura no usada; no se manipulan efectos de KWin. |
| `org.kde.KWin` `/org/kde/KWin/NightLight` | propiedades de solo lectura `available`, `enabled`, `running`, `mode`, `currentTemperature`, `targetTemperature`, `daylight`, `inhibited`; métodos `inhibit()`/`uninhibit(uint)`, `preview(uint)`, `stopPreview()` | Host: `available=true`, `enabled=false`, `running=false`, `mode=0`, `currentTemperature=6500`, `targetTemperature=4000`, `daylight=true`, `inhibited=false`. No hay setter D-Bus de `Active`/temperatura. | `caparazon-wm nightlight` lee/escribe `kwinrc`, no este objeto. |
| `org.kde.KWin` `/org/kde/KWin/ScreenShot2` | `CaptureActiveScreen`, `CaptureActiveWindow`, `CaptureArea`, `CaptureInteractive`, `CaptureScreen`, `CaptureWindow`, `CaptureWorkspace` (con `QDBusUnixFileDescriptor`) | Servicio expuesto; no invocado. Caparazón usa `spectacle` vía CLI. | `caparazon-wm screenshot` (Spectacle). |
| `org.kde.KWin` `/org/kde/KWin/BlendChanges` | `start()`, `start(int delay)` | Expuesto; no invocado. | No usado; las transiciones de fondo en curso van por el plugin de wallpaper. |
| `org.kde.KWin` `/WindowsRunner` | `org.kde.krunner1.Match`, `Actions`, `Run` | Expuesto por KWin; no usado. | No aplica (lanzador propio). |
| `org.kde.plasmashell` `/PlasmaShell` | `color()`, `wallpaper(uint screenNum)`, `setWallpaper(QString plugin, QVariantMap parameters, uint screenNum)`, `evaluateScript`, `dumpCurrentLayoutJS`, `refreshCurrentShell`, `grabContainmentImage`, `activateLauncherMenu`, `toggleDashboard`, `toggleWidgetExplorer`, `toggleActivityManager`, `setDashboardShown`; señales `colorChanged`, `wallpaperChanged`, `shellChanged` | Activo. Métodos mutantes (`setWallpaper`, `evaluateScript`, `changeShell`…): **no deben llamarse en pruebas ni desde QML**. | No usado aún de forma directa; el plugin de wallpaper en curso es la vía prevista para fijar el fondo de KDE. |
| `org.kde.plasmashell.accentColor` `/AccentColor` | `setAccentColor(uint accentColor)` | Servicio activo; **solo método de escritura**, sin getter propio. El formato exacto del entero no se probó (no se ejecutó). Leer el acento desde `kdeglobals` o usar `plasma-apply-colorscheme --accent-color`. | No usado. |
| `org.kde.plasmashell` `/org/kde/osdService` | `osdProgress`, `osdText`, `brightnessChanged`, `screenBrightnessChanged`, `volumeChanged`, `microphoneVolumeChanged`, `powerProfileChanged`, `virtualDesktopChanged`, `wifiEnabledChanged`, `bluetoothEnabledChanged`, `showText`, etc. | Expuesto; métodos que muestran OSD en Plasma. No invocado. | No usado; la shell pinta sus propios indicadores. |
| `org.kde.kglobalaccel` `/kglobalaccel` | `actionList`, `allActionsForComponent`, `allComponents`, `getComponent`, `getGlobalShortcutsByKey`, `setShortcutKeys`, `setForeignShortcutKeys`, `blockGlobalShortcuts`, señales `yourShortcutsChanged` | Activo. `~/.config/kglobalshortcutsrc` usa `[services][net.local.caparazon-menu.desktop] _launch=Meta` (ID nuevo; el antiguo `net.local.quickshell-2.desktop` se limpia) y libera el lanzador de plasmashell a `Alt+F1`. La copia en `~/.local/share/kglobalaccel` es ejecutable (755) y con shebang `#!/usr/bin/env xdg-open` para que KIO la acepte al instante. | `install.sh install_shortcut/bind_shortcut_key/free_meta_for_caparazon`; registro en caliente vía `doRegister` + `setShortcutKeys` (actionId de 4 strings, **flags 6 = SetPresent (2) + NoAutoloading (4)**; con flags 4 la acción queda `isPresent=false` y aunque D-Bus la liste, pulsar Meta no dispara nada). |
| `org.kde.KScreen` `/` y `kscreen-doctor` | D-Bus: `backend()`, `requestBackend(QString, QVariantMap)`, `quit()`; CLI `kscreen-doctor --json -o`, `--help`, `-o`, y setters `output.<name>.mode/scale/rotation/...` | `kscreen-doctor` devuelve JSON; host: `DP-2` prioridad 1, `eDP-1` prioridad 2, escala 1 en ambas. `org.kde.KScreen` solo expone backend/quit, no la configuración de salidas. | `caparazon-wm primary-output` usa `kscreen-doctor --json -o`; `MonitorsPanel` es solo niri. |
| `org.kde.ActivityManager` `/ActivityManager/Activities` | `ListActivities`, `CurrentActivity`, `ActivityInformation`, `SetCurrentActivity`, `AddActivity`, señales `ActivityAdded/Changed/Removed`, `CurrentActivityChanged` | Servicio activo con actividad por omisión; no usado. | No usado. |

### 2.3 Energía, brillo, sesión y bloqueo

| Servicio / objeto | Miembros reales verificados | Acceso y estado en el host | Uso actual en Caparazón |
| --- | --- | --- | --- |
| `org.kde.Solid.PowerManagement` `/org/kde/Solid/PowerManagement` | `currentProfile()`, `profileChanged(QString)`, `isActionSupported(QString)`, `supportedActions` implícitas por señales, `batteryRemainingTime`, `isBatteryConservationModeEnabled`, `chargeStartThreshold`, `chargeStopThreshold`, `refreshStatus`, `reparseConfiguration`, `loadProfile(bool)` | Host: `currentProfile()` → `AC`; `isActionSupported("PowerProfile")` → `false`; **no existe** `/Actions/PowerProfile` (PowerDevil no tiene PPD en este host). | `SolidPowerProfile` intenta el objeto ausente, recibe lista vacía y cae a `SteamOSPowerProfile`; no es un fallo visible pero gasta una llamada. |
| `org.kde.Solid.PowerManagement` `/Actions/PowerProfile` | `currentProfile`, `profileChoices`, `setProfile` | No existe en este host (requiere backend power-profiles-daemon). En un KDE con PPD sí es la API de perfil energético. | Backend `solid` de `caparazon-wm power-profile` cuando está listo. |
| `power-profiles-daemon` | `powerprofilesctl list/get/set` (no es D-Bus directo del CLI) | No instalado en el host (`powerprofilesctl` ausente). | Backend `ppd` opcional. |
| `steamosctl` | `get-performance-profile` → `Performance Profile: performance`; `get-available-performance-profiles` → `balanced`, `low-power`, `performance`; `set-performance-profile`, `switch-to-game-mode` | Presente y funcional como usuario. | Backend `steamos` activo: `caparazon-wm power-profile` devuelve `{"profile":"performance","choices":["balanced","low-power","performance"],"backend":"steamos"}`. |
| `org.kde.Solid.PowerManagement` `/Actions/BrightnessControl` | `brightness()`, `brightnessMax()`, `brightnessMin()`, `brightnessSteps()`, `setBrightness(int)`, `setBrightnessSilent(int)` | Host: 4904 / 10000 / 0 / 20 pasos. | No usado; la shell lee sysfs. |
| `org.kde.ScreenBrightness` `/org/kde/ScreenBrightness` y `/display0` | raíz: `DisplaysDBusNames`, `AdjustBrightnessRatio(double, uint)`, `AdjustBrightnessStep(uint, uint)`, señales `BrightnessChanged`, `BrightnessRangeChanged`; `display0`: propiedades `Brightness`, `MaxBrightness`, `IsInternal`, `Label`; métodos `SetBrightness(int, uint flags)`, `SetBrightnessWithContext(int, uint flags, QString)` | Host: `DisplaysDBusNames=["display0"]`; `Brightness=4904`, `MaxBrightness=10000`, `IsInternal=true`, `Label="Pantalla integrada"`. Los métodos de escritura **no se invocaron**; el significado de `flags` no se pudo verificar en XML instalado. | No usado. |
| `org.kde.Solid.PowerManagement` `/Actions/SuspendSession` | `suspendToRam()`, `suspendHybrid()`, `suspendToDisk()`, señales `aboutToSuspend`, `resumingFromSuspend` | Expuesto; no invocado. | `PowerMenu.qml` llama `systemctl suspend`. |
| `org.kde.Shutdown` `/Shutdown` | `logout()`, `logoutAndReboot()`, `logoutAndShutdown()`, `saveSession()` | Expuesto; solo `logout()` se usa. | `caparazon-wm logout` llama `logout()` en KWin. |
| `org.kde.screensaver` `/ScreenSaver` (y `org.freedesktop.ScreenSaver` `/ScreenSaver`) | `Lock()`, `GetActive()`, `GetActiveTime()`, `Inhibit(name, reason)`, `SetActive(bool)`, `SimulateUserActivity()`, señales `ActiveChanged`, `AboutToLock`; `configure()` | Expuesto; `Lock()` no se invocó. El bloqueo/PAM es de KDE/kscreenlocker. | `PowerMenu.qml` llama `loginctl lock-session`. |
| `org.kde.ksmserver` `/KSMServer` (`org.kde.KSMServerInterface`) | `closeSession()`, `currentSession()`, `isShuttingDown()`, `saveCurrentSession()`, `restoreSession()`, `logout` de KDE | Expuesto; no invocado. | No usado. |
| `org.kde.NightTime` `/org/kde/NightTime/Manager` | `Subscribe(QVariantMap)`, `Unsubscribe(uint)`, `Version`, señal `Refreshed(QVariantMap)` | Servicio de KnightTime (programación claro/oscuro). No se llamó a `Subscribe` ni se verificó el esquema de `data`. | No usado. La shell tiene su propio `ThemeStyle.autoStyle` por hora. |

### 2.4 Portales XDG, notificaciones, portapapeles y búsqueda

- **`org.freedesktop.portal.Desktop`** sirve, entre otros:
  `Settings` (v1), `Notification`, `Wallpaper` (v1, `SetWallpaperURI`/`SetWallpaperFile`),
  `Screenshot`, `ScreenCast`, `Inhibit`, `GameMode` (`Active=false`),
  `PowerProfileMonitor` (`power-saver-enabled=false`), `GlobalShortcuts` (v2),
  `Clipboard`, `OpenURI`, `FileChooser`, `RemoteDesktop`, `InputCapture`,
  `Secret`, `Location`, `Account`, `Print`, `Trash`, `Background`, `Camera`,
  `DynamicLauncher`, `Email`, `MemoryMonitor`, `NetworkMonitor`,
  `ProxyResolver`, `Realtime`, `Usb`, y la implementación
  `org.freedesktop.impl.portal.desktop.*` (KDE, GTK, holo, gamescope,
  plasmanotify, kwallet).
  - Son interfaces para aplicaciones (a menudo sandbox/Flatpak) con
    `parent_window`, sesiones y permisos; no sustituyen al CLI de la shell
    nativa ni son la vía primaria para leer el escritorio. Toda llamada con
    `parent_window`/sesión puede abrir diálogo o requerir permiso; no se
    invocaron en esta verificación.
  - **`Settings`** devolvió para `org.freedesktop.appearance`:
    `color-scheme=1` (oscuro), `contrast=0`, `reduced-motion=0` y
    `accent-color≈(0.3098, 0.2157, 0.4314)` ≈ `rgb(79,55,110)`. Este último
    coincide con `[Colors:Selection] BackgroundNormal` de `kdeglobals`, no
    con `[General] AccentColor=113,79,158`; **no usarlo como fuente de
    acento sin validarlo**.
  - **`Wallpaper`** (`SetWallpaperURI`/`SetWallpaperFile`) existe, pero es
    una vía con posible diálogo/permiso según implementación; el plugin de
    wallpaper en curso y `PlasmaShell.setWallpaper` son la vía nativa de
    Plasma. No se llamó al portal.
  - **`Notification`** es la puerta para apps sandbox; el backend que la
    implementa termina entregando a `org.freedesktop.Notifications`, que en
    este host es la shell. No es una API para que la shell lea notificaciones
    de KDE.
- **`org.kde.klipper`**: el nombre está registrado y su propietario es
  `plasmashell`, pero en esta sesión **no hay objeto introspectable**
  (`/` solo expone `org.freedesktop.DBus.*`; `/klipper` no existe y
  `qdbus6 org.kde.klipper` no lista más rutas). El paquete contiene
  `libklipper.so.6` (con la cadena de interfaz `org.kde.klipper.klipper`) y
  el plugin QML privado de portapapeles, y `kglobalshortcutsrc` conserva
  acciones de portapapeles, pero la API D-Bus no es utilizable/comprobable
  en este host. La shell ya tiene su propio historial (`wl-paste --watch` +
  `clipboard-history.json`) y su modo portapapeles en `AppMenu`.
- **KRunner / Baloo**: `org.kde.krunner /App` expone `display`, `toggleDisplay`,
  `query`, `querySingleRunner`, `displayWithClipboardContents`; KWin expone
  `/WindowsRunner` (`org.kde.krunner1.Match/Run`). `krunner` y `baloo` están
  instalados, pero el servicio `kde-baloo.service` está deshabilitado en el
  host. No hay una API de búsqueda para una UI externa (el D-Bus de KRunner
  abre su propia ventana; los runners implementan `org.kde.krunner1`). La
  shell mantiene su lanzador propio (`AppMenu`).
- **KDE PIM/Akonadi/KOrganizer**: no instalados en el host (`pacman -Qq` no
  muestra paquetes de PIM). No hay daemon de calendario/eventos de KDE que
  consumir; el calendario de la shell es `gcal.py`/iCal.
- **StatusNotifier**: `org.kde.StatusNotifierWatcher` en
  `/StatusNotifierWatcher` con `RegisteredStatusNotifierItems`,
  `RegisterStatusNotifierItem`, `RegisterStatusNotifierHost`; es el estándar
  que ya consume `Quickshell.Services.SystemTray` (bandeja de la shell). Los
  iconos de bandeja de KDE Connect, Spectacle, etc. ya aparecen por aquí.

### 2.5 Configuración, temas y paquetes (KConfig/KPackage/CLI)

Herramientas verificadas en el host: `kreadconfig6`, `kwriteconfig6`,
`kscreen-doctor`, `plasma-apply-colorscheme`, `plasma-apply-lookandfeel`,
`plasma-apply-wallpaperimage`, `qdbus6`, `gdbus`, `busctl`,
`dbus-monitor`, `kbuildsycoca6/5`, `steamosctl`, `ddcutil` (no `playerctl`).

Estado real observado en archivos de usuario (solo lectura):

- `~/.config/kdeglobals`:
  - `[General] ColorScheme=Caparazón`, `AccentColor=113,79,158`,
    `accentColorFromWallpaper=true`;
  - `[KDE] LookAndFeelPackage=org.caparazon.shell.desktop`,
    `widgetStyle=Breeze`, `SingleClick=` (vacío);
  - `[Icons] Theme=Papirus-Dark`, `[Sounds] Theme=COSMIC`.
- `~/.config/plasmarc`: `[Theme] name=caparazon`;
  `[Wallpapers] usersWallpapers=…` (rutas del usuario).
- `~/.config/kwinrc`: `[Desktops] Number=4, Rows=1`;
  `[org.kde.kdecoration2] library=org.kde.kwin.aurorae`,
  `theme=__aurorae__svg__Caparazón`;
  `[NightColor] Active=false, Mode=0, NightTemperature=4000`;
  `[Script-polonium]` y estado de mosaicos `[Tiling]…`.
  `kwinoutputconfig.json` también existe.
- `~/.config/kscreenlockerrc`: `[Daemon] Timeout=0`;
  `[Greeter] WallpaperPlugin=org.kde.image` y fondo del greeter. El bloqueo
  es de KDE (kscreenlocker/PAM); la shell no debe reimplementarlo.
- `~/.config/powerdevilrc`: perfil de batería/AC y tiempos de pantalla;
  `powermanagementprofilesrc` existe.
- `~/.config/kglobalshortcutsrc`: el atajo de Caparazón es
  `net.local.caparazon-menu.desktop` → `Meta` con helper `caparazon-shell-ipc`; el
  lanzador de plasmashell queda liberado a `Alt+F1`; el instalador limpia el
  ID antiguo `net.local.quickshell-2.desktop` y las entradas heredadas
  `net.local.caparazon-configs/power/screenshot`. También están las acciones de
  `ksmserver` (`Lock Session=Meta+L`, etc.), `kmix` (teclas de volumen),
  `kwin` y `plasmashell` (`toggle do not disturb` sin tecla).
- `~/.config/plasmanotifyrc`: en esta sesión solo tiene
  `[Applications][…] Seen=true`; no hay clave de No molestar.
- `kreadconfig6`/`kwriteconfig6` están disponibles; `kwriteconfig6 --notify`
  es lo que usa `caparazon-wm` para que KWin repare `kwinrc` tras cambios de
  luz nocturna.
- `plasma-apply-colorscheme --help` confirma `--accent-color <accentColor>`
  (nombre SVG o `#rrggbb`) y `--list-schemes`; `plasma-apply-lookandfeel`
  confirma `--apply <paquete>`, `--list`, `--keep-auto`, `--resetLayout`.
- Temas instalados en `$XDG_DATA_HOME`:
  `plasma/look-and-feel/org.caparazon.shell[.light|.perla].desktop`,
  `plasma/desktoptheme/{caparazon,caparazon-light,caparazon-perla}`,
  `aurorae/themes/{Caparazón,CaparazónLight,CaparazónPerla}` (verificado al menos
  `Caparazón/metadata.json`) y `color-schemes/Caparazón*.colors`, además de
  `Nothing.colors`, `MambaNegra.colors` y temas del sistema. El tema global
  activo es `org.caparazon.shell.desktop`.
- En el repositorio: `scripts/kde-theme-sync.py` (1831 líneas) instala,
  sincroniza, imprime configuración, aplica con `--apply` y desinstala;
  `--sync` no llama a `plasma-apply-*` ni a `kwriteconfig6` (solo `--apply`
  lo hace). `install.sh` ejecuta `--install --sync --no-apply` y crea
  `~/.local/bin/caparazon-kde-theme`. No hay ningún hook en runtime que llame a
  `caparazon-kde-theme --sync` cuando cambia la paleta de la shell.

### 2.6 Qué es solo lectura y qué requiere permiso o escritura

- **Solo lectura, ya verificado:** introspección (`qdbus6`), propiedades de
  KWin/KScreen/ScreenBrightness/NightLight/StatusNotifier, `kreadconfig6`,
  `kscreen-doctor --json -o`, `caparazon-wm detect/active-output/
  primary-output/workspaces/windows/power-profile/brightness/nightlight/
  icon-theme`, `qdbus6 org.freedesktop.portal.Settings.ReadAll`,
  `busctl --json=short call … Get`, `org.ezku.Desktops.GetState`.
- **Expuesto pero no ejecutado (escritura/cambio de sesión):**
  `PlasmaShell.setWallpaper/evaluateScript/…`,
  `accentColor.setAccentColor`, `ScreenBrightness.*.SetBrightness`,
  `BrightnessControl.setBrightness`, `SuspendSession.suspend*`,
  `Shutdown.logout*`, `ScreenSaver.Lock/SetActive`,
  `NightLight.preview/inhibit/uninhibit`, `Effects.loadEffect/toggleEffect`,
  `KWin.setCurrentDesktop`, `KWin.window-action` (este último sí se usa en
  producción). No se invocaron en este análisis.
- **Portal/permiso:** cualquier portal XDG con `parent_window`/sesión
  (`Screenshot`, `ScreenCast`, `GlobalShortcuts`, `Wallpaper`,
  `RemoteDesktop`, `FileChooser`, `Location`, etc.) puede mostrar diálogo o
  depender de la implementación activa; no usarlo como sustituto del CLI
  nativo en una shell de escritorio sin evaluar UX y permisos. `Settings`
  no pide diálogo, pero el acento devuelto no coincide con `AccentColor`
  (ver §2.4).
- **Fuera de alcance por reglas del proyecto:** todo lo que exija `sudo`,
  escribir en `/usr`, `/etc`, `/opt` o instalar paquetes en el host. Los
  temas Caparazón se instalan en `$XDG_DATA_HOME`; no se toca `/usr`.

---

## 3. Mapa KDE → shell (qué consumir de KDE y cómo delegar)

Leyenda: **Estado** = cómo está hoy en Caparazón; **Prioridad** = P0/P1/P2 de
§1.2. Todos los archivos citados son del repositorio.

### 3.1 Tema, color, iconos, cursor y sonidos

| Tema KDE → shell | Archivos de Caparazón afectados | API/archivo KDE concreto | Estado actual y delegación propuesta | Ganancia | Riesgo | Esfuerzo | Prioridad |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Acento y paleta dinámica** | [`theme/MatugenPalette.qml`](../theme/MatugenPalette.qml), [`theme/ThemeStyle.qml`](../theme/ThemeStyle.qml), `~/.cache/caparazon/colors*.json`, doc [`docs/kde-theme.md`](kde-theme.md) | `kdeglobals [General] AccentColor` leído por `kreadconfig6`/parser; servicio de usuario externo `accent-theme` (fuente `auto`: `kde`) que ejecuta Matugen y publica `colors*.json`; alternativa `plasma-apply-colorscheme --accent-color` para escribir | Ya funciona vía `accent-theme` en Plasma; la shell observa `colors*.json` con `FileView watchChanges`. **Delegar**: mantener a `accent-theme` como dueño de KDE→shell; no reimplementar Matugen en QML; exponer diagnóstico en CLI/doctor (ver §6) y documentar que sin `accent-theme` la paleta cae a la de respaldo. Evitar leer el portal `Settings` como sustituto (dato observado discrepante). | Una sola paleta entre apps KDE, Kvantum/GTK y shell. | Dependencia de un motor externo en `~/.local/share/accent-theme`; si KDE cambia `AccentColor` mientras la shell está cerrada, la paleta se actualiza al arrancar por el `ExecStartPre` de `accent-theme`. | S/M | P2 (mantener; diagnóstico P2) |
| **Tema global Caparazón / Plasma / Aurorae** | [`scripts/kde-theme-sync.py`](../scripts/kde-theme-sync.py), [`integration/kde/`](../integration/kde/README.md), [`install.sh`](../install.sh), doc [`docs/kde-theme.md`](kde-theme.md) | KPackage de usuario en `$XDG_DATA_HOME`: `plasma/look-and-feel/org.caparazon.shell*.desktop`, `plasma/desktoptheme/caparazon*`, `aurorae/themes/Caparazón*`, `color-schemes/Caparazón*.colors`; `kdeglobals`, `plasmarc`, `kwinrc`, `kcminputrc`, `ksplashrc` | Instalado y activo en el host; `--sync` regenera desde la paleta activa, pero actualmente es manual. **Delegar/propagar**: conectar `--sync` (no `--apply`) a cambios de paleta mediante CLI o unidad `systemd.path`; mantener `--apply` como acción explícita del usuario en Ajustes/KDE. | KDE y shell sin deriva de color y SVG; splash/kanji coherentes. | Recolorear cientos de SVG y reconstruir tema en cada cambio puede costar CPU/IO si no se debounce; KSvg cachea SVG (puede requerir reseleccionar tema). `--apply` automático pisaría preferencias del usuario. | M | P1/P2 |
| **Tema de iconos** | [`modules/icons/IconThemeWatcher.qml`](../modules/icons/IconThemeWatcher.qml), [`modules/icons/IconTheme.js`](../modules/icons/IconTheme.js), [`modules/icons/IconResolver.qml`](../modules/icons/IconResolver.qml), [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py) (`icon_theme_state`) | `kdeglobals [Icons] Theme`; Qt `KDEPlatformTheme` (`QT_QPA_PLATFORMTHEME=kde`); `kreadconfig6 --file kdeglobals --group Icons --key Theme`; directorios `$XDG_DATA_DIRS/icons`, `$XDG_DATA_HOME/icons`, `~/.icons` | **Hueco**: en KDE el QML deja que Qt resuelva iconos (correcto, según contrato de `IconResolver`), pero el CLI `icon-theme` solo lee la config de niri y devuelve `DEFAULT_ICON_THEME=Papirus-Dark` (`configured:false`). En el host coincide con KDE por casualidad. **Cambiar** `icon_theme_state` para que, en `detect_compositor()=="kwin"`, lea `kdeglobals` (con `kreadconfig6` o parser INI reutilizable) y devuelva `current`, `search` con herencias; mantener niri intacto. Opcional P2: hacer que el orden del dock (`appIconThemeOrder`) prefiera el tema KDE si es rectangular, conservando el respaldo Papirus/Breeze. | `caparazon doctor` y estado reales; iconos de dock coherentes con KDE sin quitar la protección contra Tela-circle. | Cambiar el orden del dock puede alterar la apariencia ya ajustada; por eso va separado de la lectura del CLI. El reinicio de shell por cambio de iconos sigue siendo necesario porque Qt cachea el tema al arrancar (Quickshell no expone `QIcon::setThemeName` en runtime). | S (lectura) / M (dock) | P1 (lectura) / P2 (dock) |
| **Tema de cursor** | [`modules/icons/IconThemeWatcher.qml`](../modules/icons/IconThemeWatcher.qml), [`modules/icons/IconTheme.js`](../modules/icons/IconTheme.js), [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py) (`kde_theme_sync`, `cursor_theme_*`), [`scripts/caparazon-shell`](../scripts/caparazon-shell) | `kdeglobals [cursor] theme`; KWin/Plasma aplican el cursor; bajo niri `caparazon-wm kde-theme-sync` lo copia a `config.kdl` y a GTK | Funciona el espejo KDE→niri/GTK. **Hueco**: `IconThemeWatcher` reinicia la shell si cambia `[cursor] theme` (`applyCursor` → `requestRestart`). El cursor no lo pinta Quickshell. **Cambiar**: en `IconTheme.js` separar decisión de icono (reinicia) y cursor (solo dispara `kde-theme-sync`), manteniendo el aviso si el archivo se pierde. | Evita reinicios innecesarios de la shell y parpadeo de la UI al cambiar cursor. | Bajo: actualizar contrato de tests que hoy esperan el reinicio. | S | P1 |
| **Sonidos de eventos** | [`scripts/playsound.sh`](../scripts/playsound.sh), [`modules/secondmenu/ShellConfigPanel.qml`](../modules/secondmenu/ShellConfigPanel.qml), `shell.qml` | `kdeglobals [Sounds] Theme`; temas XDG de sonido en `$XDG_DATA_DIRS/sounds` / `$XDG_DATA_HOME/sounds` | Ya lee el tema en cada reproducción y cae a `freedesktop`/`ocean`/`oxygen`; en el host `Theme=COSMIC`. **Delegar**: mantener KDE como dueño del tema; no duplicar assets de sonido. Opcional: fallback a `canberra-gtk-play`/`paplay` si falta `mpv`. | Cero cambios necesarios; ya integrado. | Si el tema no existe, el script queda silencioso (el contrato actual lo permite). | — | P0 mantener |
| **Variante claro/oscuro de KDE** | [`theme/ThemeStyle.qml`](../theme/ThemeStyle.qml), [`scripts/kde-theme-sync.py`](../scripts/kde-theme-sync.py) (`--variant` (`caparazon`, `light` o `perla`)), `integration/kde/look-and-feel/*/contents/defaults` | `kdeglobals [General] ColorScheme`, `LookAndFeelPackage`; `ThemeStyle` `style`/`profile` | Hoy aplicar variante es manual (`caparazon-kde-theme --apply --variant light`). **Propuesta P2**: mapear el `lightSurface`/perfil de la shell y `auto` a la variante KDE correspondiente al sincronizar, sin cambiar la preferencia del usuario sin opt-in. | Sesión KDE clara/oscura acorde con la paleta activa. | Puede chocar con la preferencia de tema global del usuario; hacerlo solo en modo «seguir shell» explícito. | M | P2 |

### 3.2 Escritorio, ventanas, entrada y efectos

| Tema KDE → shell | Archivos de Caparazón afectados | API/archivo KDE concreto | Estado actual y delegación propuesta | Ganancia | Riesgo | Esfuerzo | Prioridad |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Escritorios virtuales y ocupación** | [`modules/bar/WorkspacesService.qml`](../modules/bar/WorkspacesService.qml), [`modules/bar/Workspaces.qml`](../modules/bar/Workspaces.qml), [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py) (`workspaces_state_kwin`, `watch_workspaces`, `workspace_switch`), [`integration/kwin/ezkudesktops/contents/code/main.js`](../integration/kwin/ezkudesktops/contents/code/main.js), [`integration/bin/ezku-desktops-daemon.py`](../integration/bin/ezku-desktops-daemon.py) | `org.kde.KWin /VirtualDesktopManager` (`desktops`, `current`, señales); `org.kde.KWin.setCurrentDesktop`; puente propio `org.ezku.Desktops /Desktops GetState` y `~/.cache/ezku-desktops.json` | **Hueco verificado**: el puente publica `occupied`, `perOutput`, `focusedScreen` y `occupiedPerOutput` (host: 4 escritorios ocupados; `focusedScreen=DP-2`), pero `workspaces_state_kwin` solo rellena `current` y `desktops`; `WorkspacesService` ignora el caché cuando el CLI responde. **Cambiar**: en `workspaces_state_kwin`, fusionar el estado del puente validando `bootId` (leer `~/.cache/ezku-desktops.json` o `GetState`) sin sustituir los desktops de KWin si el CLI respondió; exponer también `focusedScreen`. Mantener el contrato de `test_caparazon_wm.py` (claves actuales) y añadir prueba con caché temporal. | La barra marca escritorios con ventanas y foco por monitor como en niri; no se pierde el trabajo ya hecho en `ezkudesktops`. | Cache obsoleto tras reinicio: validar `bootId` (ya lo hace el daemon); no inventar ocupación si el puente no está cargado; el D-Bus `GetState` devuelve un formato de líneas distinto al JSON del caché. | S | P1 |
| **Actividades de KDE** | `modules/bar/Workspaces.qml`, `modules/secondmenu/CalendarPanel.qml` (si se mostrara), CLI `caparazon-wm` | `org.kde.ActivityManager /ActivityManager/Activities`: `ListActivities`, `CurrentActivity`, `ActivityInformation`; `kwinrc [Desktops]` es independiente de actividades | No usado. Las actividades de KDE existen pero la barra modela escritorios virtuales; mezclarlas sin diseño duplicaría el pager. **Propuesta P2**: añadir solo lectura de actividad actual/nombre a un comando `caparazon-wm activity` o al chip de escritorios si el usuario las usa; no sustituir escritorios. | Contexto de actividad en KDE; opcional. | Bajo valor en SteamOS (una actividad por omisión); complejidad de UI. | M | P2 |
| **Ventana activa y lista de ventanas** | [`modules/bar/ActiveWindowService.qml`](../modules/bar/ActiveWindowService.qml), [`modules/dock/Dock.qml`](../modules/dock/Dock.qml), [`modules/bar/KWinWindowAction.js`](../modules/bar/KWinWindowAction.js), [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py) (`windows_state_kwin`, `window_action_kwin`), `ezkudesktops` | KWin Scripting/API de ventanas (`workspace.activeWindow`, `windowList`, `caption`, `minimized`, `frameGeometry`, `desktopFileName`, `skipTaskbar`); `/Scripting`; `KWinWindowAction.js` | Funciona en el host: `caparazon-wm windows` devuelve `appId`, `title`, `appIds` y `windows[]`; el dock enfoca/minimiza/restaura con `KWinWindowAction.js`. `KWinActiveTitle.js` queda como script histórico no usado por `ActiveWindowService` (el contrato `test_active_window_service_cli.py` exige que no se use). **Delegar**: mantener KWin como fuente; no añadir `ext-foreign-toplevel` ni otro watcher; limpiar/documentar el script legado solo si se confirma que no lo carga nadie. | Sin coste; evita duplicar watchers. | Los scripts de KWin son API interna con cambios entre versiones; ya están aislados con `try/catch` y pruebas de plantilla. | S (limpieza/documentación) | P2 |
| **Pantalla completa, smart-hide y modo juego** | [`modules/corners/ScreenCorners.qml`](../modules/corners/ScreenCorners.qml), [`modules/bar/BarSmartHide.js`](../modules/bar/BarSmartHide.js), [`modules/dock/DockSmartHide.js`](../modules/dock/DockSmartHide.js), [`modules/wallpaper/WallpaperLayer.qml`](../modules/wallpaper/WallpaperLayer.qml), `ezkudesktops/main.js`, `caparazon-wm.py` | API de scripts KWin (`window.fullScreen`/`fullScreenChanged`; confirmar el nombre exacto en KWin 6.7.3 antes de codificar), `KWin /Effects` (`activeEffects`, `loadedEffects`), `KWin /KWin.showingDesktop`; `fullscreen` ya cargado como efecto del compositor | `ScreenCorners.qml` aproxima pantalla completa comparando `windows` con el tamaño del monitor; `BarSmartHide`/`DockSmartHide` usan geometría; `WallpaperLayer` no pausa vídeo/Ken Burns en pantalla completa. **Ampliar** `ezkudesktops/main.js` para publicar `fullscreen: c.fullScreen === true` (y opcionalmente `maximized`) por ventana, conectando `fullScreenChanged`/`maximizedChanged`; `caparazon-wm windows` lo reenvía; usarlo en `ScreenCorners` (fallback geometría) y para pausar fondo animado en pantalla completa/juego (ahorro en SteamOS). Leer `activeEffects` solo como diagnóstico; no tocar efectos del usuario. | Ahorro de batería/GPU con fondos animados y detección exacta de fullscreen; smart-hide más fiable. | Cambio de API de KWin script entre 6.x; mantener fallback geométrico; no pausar por error si `windows` aún no llegó. | M | P1 (fullscreen)/P2 (efectos) |
| **Atajos globales** | [`integration/shortcuts/caparazon-menu.desktop.in`](../integration/shortcuts/caparazon-menu.desktop.in), [`install.sh`](../install.sh) (`install_shortcut`, `bind_shortcut_key`, `free_meta_for_caparazon`), [`integration/bin/caparazon-shell-ipc.sh`](../integration/bin/caparazon-shell-ipc.sh), `shell.qml` (`IpcHandler menu/menu2/power/overlays`) | `kglobalshortcutsrc` `[services][net.local.caparazon-menu.desktop] _launch=Meta` + `X-KDE-GlobalAccel-CommandShortcut=true` con `Exec=<BIN_DIR>/caparazon-shell-ipc menu toggle`; copia en `~/.local/share/kglobalaccel` con shebang y modo 755 (KIO rechaza `.desktop` no ejecutables fuera de `applications/`); `org.kde.kglobalaccel doRegister` + `setShortcutKeys` (actionId de 4 campos, flags 6 = SetPresent + NoAutoloading); portal `GlobalShortcuts` v2 | Funciona Meta para el menú; el instalador migra el ID antiguo `net.local.quickshell-2.desktop` y limpia `net.local.caparazon-configs/power/screenshot`, además de liberar Meta de las claves activas del lanzador de plasmashell (conservando `Alt+F1`, sus defaults y demás atajos activos). El wrapper resuelve `quickshell` aunque el PATH de la unidad transitoria de systemd no incluya `~/.local/bin`. **Mantener** el mecanismo `.desktop` + KGlobalAccel (no el portal, que pide diálogo/sesión para app nativa). Opcional P2: publicar atajos para `menu2`, `power`, `dnd` una vez exista CLI. | Atajos nativos de KDE sin proceso extra; coherencia con Configuración del Sistema; Exec estable independiente de la ruta de la shell. | Conflictos de teclas; KGlobalAccel no dispara dos acciones con la misma tecla (ya resuelto con Meta/Alt+F1); KGlobalAccelD en KWin puede cachear KService hasta reiniciar la sesión: el ID nuevo y el registro D-Bus en caliente evitan el Exec antiguo, pero si el atajo no responde hay que reiniciar la sesión. | S/M | P2 |
| **Búsqueda y lanzador (KRunner/Baloo)** | [`modules/appmenu/AppMenu.qml`](../modules/appmenu/AppMenu.qml), [`modules/appmenu/AppMenuLogic.js`](../modules/appmenu/AppMenuLogic.js), [`modules/secondmenu/openapp.sh`](../modules/secondmenu/openapp.sh) | KRunner `org.kde.krunner /App` (`display`, `query…`), runners `org.kde.krunner1`, Baloo (`kde-baloo.service` deshabilitado) | No integrar KRunner dentro de AppMenu ni al revés: el shell ya escanea `.desktop`, calcula frecuencias y resuelve iconos; KRunner no ofrece una API de consulta limpia para UI externa y Baloo está deshabilitado en SteamOS. Dejar ambos independientes; opcional P2 exponer `caparazon menu` en un `.desktop` visible si el usuario quiere abrirlo desde KRunner (hoy es `NoDisplay=true` por ser atajo global). | No duplicar indexado ni resultados; menos memoria/CPU. | Ninguno si se deja como está. | — | P0 no portar |
| **Calendario/PIM de KDE** | [`modules/secondmenu/CalendarService.qml`](../modules/secondmenu/CalendarService.qml), [`modules/secondmenu/gcal.py`](../modules/secondmenu/gcal.py), [`modules/secondmenu/CalendarPanel.qml`](../modules/secondmenu/CalendarPanel.qml) | Akonadi/KOrganizer/PIM no instalados en el host; no hay D-Bus de eventos verificado | Mantener gcal.py/iCal locales (Google Calendar) y la UI existente; no añadir Akonadi/KDE PIM como dependencia en SteamOS. | Evita dependencias pesadas ausentes. | Ninguno. | — | P0 no portar |

### 3.2.1 Superficies layer-shell, KWin Overview y normas de scope

KWin crea una `LayerShellV1Window` para cada superficie `zwlr_layer_shell_v1`
y decide su tipo de ventana con `scopeToType()` en
`src/layershellv1window.cpp`. El «scope» del protocolo es exactamente
`WlrLayershell.namespace` en Quickshell. Los únicos valores reconocidos por
KWin 6.7 son:

| Scope (`WlrLayershell.namespace`) | `WindowType` de KWin | Efecto en Overview |
| --- | --- | --- |
| `desktop` | `Desktop` | Fuera del `WindowHeap`; reservado para el fondo del escritorio (usarlo en widgets no interactivos dispara el bug KWin 525792 antes de 6.9). |
| `dock` | `Dock` | Fuera del `WindowHeap`; se dibuja como panel nativo y se desvanece al abrir Overview. |
| `notification` | `Notification` | Fuera del `WindowHeap`, pero **no usar**: KWin 6.7 trae `slidingnotifications` activado por defecto y desliza con un muelle las ventanas `Notification`/`CriticalNotification` al mapearlas y desmapearlas. |
| `crititical-notification` (sic en KWin) | `CriticalNotification` | Igual que `notification`: fuera del `WindowHeap`, pero dispara `slidingnotifications`. |
| `dialog` | `Dialog` | **Sí entra** en el `WindowHeap` (máscara `0x2`); con `skipSwitcher=true` colapsaría igual que `Normal`: no usar en superficies de la shell. |
| `utility` | `Utility` | Máscara `0` en `WindowFilterModel`: fuera del `WindowHeap`; no es Notification (sin `slidingnotifications`) ni popup/OSD/splash/tooltip (`canBeAnimatedByPopupOpenCloseEffect` no lo captura). Scope elegido para los overlays de Caparazón. |
| `tooltip`, `on-screen-display`, `splash` | Tipos especializados | También fuera del `WindowHeap`, pero `fadingpopups` puede fundirlos como popups/OSD/splash; no se usan en el cromo de Caparazón. |
| Cualquier otro (incluido el `"quickshell"` por defecto) | `Normal` | Entra en el `WindowHeap` de Overview. |

El efecto Overview (`src/plugins/overview/qml/Main.qml`) filtra su
`WindowHeap` con
`~Dock & ~Desktop & ~Notification & ~CriticalNotification`. Las superficies
`Normal` (como eran antes la barra, el dock, los menús y las esquinas de
Caparazón, todas con el namespace por defecto `"quickshell"`) sí entran en ese
modelo. Como KWin marca las layer-shell con `skipSwitcher=true` salvo
`desktop`, su `shouldLayout` queda en `false`: no tienen celda en el `ExpoLayout`
y, al animar el `partialActivationFactor`, su `WindowThumbnail` viaja desde la
geometría real hasta `(0, 0)` con tamaño cero. Eso produce el síntoma de «la
shell se oculta o salta a la esquina superior izquierda» al entrar en Overview
(o en la vista de cuadrícula), y también el destello de selección en el modelo
de ventanas.

Además del filtro de Overview, KWin 6.7 carga por defecto el efecto
`slidingnotifications` (`EnabledByDefault: true` en
`/usr/share/kwin-wayland/builtin-effects/slidingnotifications.json`). Su
`SlideNotificationAnimation` se aplica a toda ventana `isNotification()` o
`isCriticalNotification()`: al mapear una superficie layer-shell con scope
`notification`, KWin la desplaza con un muelle desde el borde de la pantalla
(y la funde) antes de dejarla en su sitio. Eso se percibía como una animación
de abajo hacia arriba aunque el QML sólo animara `opacity`. `utility` no cae
en ese tipo (`WindowFilterModel` le asigna máscara 0) y tampoco en
`canBeAnimatedByPopupOpenCloseEffect`, así que el compositor no añade
movimiento ni un segundo fundido.

**Contrato de Caparazón Shell:**

- **Barra y dock** (`modules/bar/Bar.qml`, `modules/dock/Dock.qml`): scope
  `dock`. KWin los trata como paneles nativos (reservan su zona exclusiva,
  sobreviven a «Mostrar escritorio» y se desvanecen limpiamente en Overview).
- **Menús y overlays modales** (`AppMenu.qml`, `SecondMenu.qml`, el capturador
  de clics de `Dock.qml`): scope `utility`. Conservan su capa
  `WlrLayer.Overlay`, quedan fuera del `WindowHeap` y no disparan
  `slidingnotifications`; nunca se usa `notification`/`crititical-notification`.
- **Esquinas de pantalla** (`modules/corners/ScreenCorners.qml`): scope
  `utility`; mantiene `WlrLayer.Overlay` y sale del `WindowHeap`.
- En **niri** el namespace es sólo metadato de identificación de capa: no
  cambia la capa, las anclas, la zona exclusiva ni el blur (la configuración
  de niri no tiene reglas globales por `namespace="quickshell"`).

Los overlays y superficies auxiliares usan también `utility`:
`PowerMenu.qml`, `BarPopup.qml`, `TrayMenu.qml`, la tarjeta de opciones de
`Clock.qml`, la ventana `keepAwakeWindow` de `shell.qml`, el visualizador y
la capa de fondo (sin cambiar su capa, anclas, máscara ni zona exclusiva), de
modo que tampoco entren en el `WindowHeap` de Overview ni los desplace
`slidingnotifications`. En niri el namespace es metadato de capa y no cambia
su comportamiento.

**Límite de KWin:** el efecto Overview dibuja los paneles `Dock` con un
`Repeater`/`WindowThumbnail` y los desvanece con
`opacity: 1 - (gridVal + overviewVal)` (merge KWin !1795; la petición de
mostrarlos sigue abierta en el bug 489791). Un shell externo no puede
mantener su barra visible dentro de Overview sin un efecto KWin propio; las
reglas KWin no cambian el `WindowType` ni el filtro del heap y los scripts
KWin no exponen el estado de Overview. Además el efecto QML se pinta en
`overlayItem()`, por encima de `WlrLayer.Overlay`. La corrección hace que la
shell se oculte de forma limpia y vuelva anclada al salir, sin desplazamientos
a la esquina ni miniaturas fantasma. Ambxst (niri/mango/Hyprland) usa su propio
`OverviewPopup` y namespaces `ambxst*` desconocidos para KWin, así que no
aporta un patrón KWin aprovechable.

### 3.3 Energía, pantalla, sesión y notificaciones

| Tema KDE → shell | Archivos de Caparazón afectados | API/archivo KDE concreto | Estado actual y delegación propuesta | Ganancia | Riesgo | Esfuerzo | Prioridad |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **Perfil energético** | [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py) (`power_profile_*`, `PowerProfileProvider`), [`modules/bar/PowerProfile.qml`](../modules/bar/PowerProfile.qml), [`modules/secondmenu/QuickSettingsPanel.qml`](../modules/secondmenu/QuickSettingsPanel.qml), [`modules/bar/resource-monitor.sh`](../modules/bar/resource-monitor.sh) | `org.kde.Solid.PowerManagement /Actions/PowerProfile` (cuando PPD existe); `org.kde.Solid.PowerManagement currentProfile` (AC/Battery, no perfil de rendimiento); `steamosctl get/set-performance-profile`; `powerprofilesctl` | El orden `solid → ppd → steamos` funciona en el host porque Solid devuelve lista vacía y `steamos` responde; `resource-monitor.sh` consulta cada 6 s. **Mejora**: en `power_profile_provider`, comprobar antes si el objeto/acción Solid existe o usar la ruta correcta según versión, y cachear el proveedor elegido mientras el proceso viva (el CLI es de un solo tiro; `resource-monitor.sh` podría seguir usando el JSON). No duplicar daemon de energía ni escribir config de PowerDevil. Mantener `steamosctl` como dueño real en SteamOS. | Menos llamadas D-Bus fallidas; estado de energía fiable en SteamOS/ROG Ally. | `currentProfile()` de Solid no es el perfil de rendimiento (es AC/Battery); no confundirlo; PPD y steamosctl pueden coexistir. | S | P2 |
| **Brillo** | [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py) (`brightness_state`, `brightness_apply`), [`modules/secondmenu/QuickSettingsPanel.qml`](../modules/secondmenu/QuickSettingsPanel.qml) (`Brillo`) | `org.kde.ScreenBrightness /org/kde/ScreenBrightness/display0` (`Brightness`, `MaxBrightness`, `IsInternal`, `Label`, `SetBrightness`/`SetBrightnessWithContext`); `PowerDevil /Actions/BrightnessControl` (`brightness`, `setBrightness`); sysfs `/sys/class/backlight`; `ddcutil` | Actualmente sysfs primero y DDC/CI de respaldo; en el host sysfs `amdgpu_bl0=65535/65535 (100 %)` mientras KDE `ScreenBrightness`/`BrightnessControl` = `4904/10000 (≈49 %)`. **Cambiar** en KWin: usar `org.kde.ScreenBrightness` (preferido, por display y con `IsInternal`/`Label`) o `BrightnessControl` (respaldo) para leer/escribir; validar el valor de `flags` (probablemente `0`) con una prueba manual antes de fijarlo; conservar sysfs/DDC como fallback para niri, sin display KDE o si D-Bus falla. | Una sola fuente de verdad; el OSD y la política de PowerDevil ven el cambio; se evita desajuste 100 %/49 %; menos necesidad de permisos sysfs. | `flags` no documentado en el XML instalado; varios displays/DDC; llamadas D-Bus con `qdbus6` añaden coste si se sondea cada segundo (hacerlo bajo demanda o al cambiar). | M | P1 |
| **Luz nocturna** | [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py) (`_nightlight_*_kde`, `nightlight_state/apply/off`), [`modules/secondmenu/QuickSettingsPanel.qml`](../modules/secondmenu/QuickSettingsPanel.qml) | `kwinrc [NightColor] Active/Mode/NightTemperature` con `kreadconfig6`/`kwriteconfig6 --notify`; `org.kde.KWin.NightLight` propiedades de solo lectura y `inhibit`/`preview` | Estado y escritura por archivo. En el host `kwinrc Active=false`, `NightTemperature=4000`; D-Bus `enabled=false`, `running=false`, `targetTemperature=4000`, `currentTemperature=6500`, `daylight=true`. **Cambiar**: leer primero `org.kde.KWin.NightLight` (fallback `kwinrc`) para reflejar `running`/`inhibited`/`daylight`/temperatura real; al activar, preservar el `Mode` del usuario si es programado (no forzar siempre constante) o pedir confirmación en el panel; al apagar, restaurar como hoy. `preview`/`inhibit` quedan para usos puntuales (p. ej. capturas con color fiel) vía CLI. | Tile fiel al estado real y respeto a la programación de KDE; menos conflictos con Preferencias. | KWin 6.3/6.5 cambian el enum `Mode` (ya hay `_kwin_constant_mode`); D-Bus no permite activar/escribir temperatura, así que `kwriteconfig6 --notify` sigue siendo necesario. | M | P1/P2 |
| **Monitores y escala** | [`theme/ShellLayout.qml`](../theme/ShellLayout.qml), [`modules/secondmenu/ShellConfigPanel.qml`](../modules/secondmenu/ShellConfigPanel.qml) (`scale.env`), [`modules/secondmenu/MonitorsPanel.qml`](../modules/secondmenu/MonitorsPanel.qml), [`scripts/caparazon-shell`](../scripts/caparazon-shell) | `kscreen-doctor --json -o` (`priority`, `scale`, `mode`); `org.kde.KScreen` solo backend/quit; KDE System Settings/KScreen es dueño de la configuración de salidas | **Delegar**: mantener KScreen como dueño en Plasma; la categoría «Niri configs» ya está oculta en KDE y `caparazon-wm monitors --apply` es solo niri; `primary-output` ya usa `kscreen-doctor --json -o` (host `DP-2` prioridad 1, `eDP-1` prioridad 2, escala 1). La escala de la shell (`QT_SCALE_FACTOR=1.25` en el host) es independiente de la escala de salida de KDE (1); no sustituirla sin validar la geometría de capas Wayland. Opcional P2: mostrar la escala/ salida de KDE en el panel como solo lectura y enlazar a Preferencias del Sistema. | Ninguna doble escritura de `kwinoutputconfig.json`; comportamiento coherente en SteamOS. | Escribir KScreen desde la shell chocaría con KDE; escalas fraccionarias + `WlrLayershell` ya tienen un workaround propio en `PowerMenu`/capas. | S/M | P2 |
| **Notificaciones, No molestar y portal** | `shell.qml` (`NotificationServer`, DND, historial), [`modules/notifications/state_store.py`](../modules/notifications/state_store.py), [`modules/bar/NotificationChip.qml`](../modules/bar/NotificationChip.qml), [`modules/secondmenu/NotificationHistory.qml`](../modules/secondmenu/NotificationHistory.qml), [`modules/bar/BatteryAlertService.qml`](../modules/bar/BatteryAlertService.qml), [`modules/appmenu/ClipboardHistoryService.qml`](../modules/appmenu/ClipboardHistoryService.qml) | `org.freedesktop.Notifications` (propietario actual quickshell); `org.freedesktop.portal.Notification` (apps sandbox); `plasmanotifyrc`; shortcut `plasmashell toggle do not disturb` (sin D-Bus público verificado) | **P0 de dueño**: en una sesión Plasma debe haber un solo dueño de `org.freedesktop.Notifications`. En este host es la shell y funciona; si plasmashell arranca su applet de notificaciones (no presente en la lista de plasmoids de este host), habría disputa al reiniciar. **Mantener** historial/DND/sonido en la shell; no intentar sincronizar DND con un método de KDE que no existe. Añadir comprobación en `caparazon doctor` (lectura de `GetServerInformation`) y, si se quiere atajo, `caparazon dnd` que escriba `quick.json` de forma atómica (`state_store.py save-quick`) aprovechando que `shell.qml` ya recarga `quick.json` en caliente. No usar el portal Notification como fuente de la shell. | Un solo daemon, sin duplicar historial; DND controlable desde CLI/atajo. | Si el usuario instala/activa el applet de notificaciones de Plasma, el dueño del bus cambia; hay que elegir explícitamente. Quickshell declara capacidades `body/actions/icon-static` (sin `body-markup`/`persistence` en el host): validar apps KDE que dependan de ellas. | S/M | P0 (dueño)/P1 (doctor)/P2 (dnd CLI) |
| **MPRIS / reproductor** | [`modules/bar/MediaChip.qml`](../modules/bar/MediaChip.qml), [`modules/secondmenu/MusicPanel.qml`](../modules/secondmenu/MusicPanel.qml), [`modules/dock/MusicWidget.qml`](../modules/dock/MusicWidget.qml), [`modules/music/DesktopVisualizer.qml`](../modules/music/DesktopVisualizer.qml) | `org.mpris.MediaPlayer2.*` (Quickshell `Mpris`); `kmix`/`mediacontrol` de KGlobalAccel para teclas multimedia | Ya se consume por el estándar; el host tiene `org.mpris.MediaPlayer2.YoutubeMusic`. KDE Connect y cualquier widget KDE ven los mismos reproductores. **Delegar**: no crear un MPRIS propio de la shell ni enlazar con D-Bus de KDE; las teclas multimedia siguen en kglobalaccel/MPRIS. | Sin trabajo; interoperabilidad total. | Ninguno. | — | P0 mantener |
| **Portapapeles / Klipper** | [`modules/appmenu/ClipboardHistoryService.qml`](../modules/appmenu/ClipboardHistoryService.qml), [`modules/appmenu/clipboard-watch.py`](../modules/appmenu/clipboard-watch.py), [`modules/appmenu/AppMenu.qml`](../modules/appmenu/AppMenu.qml) | `org.kde.klipper` (objeto no introspectable en el host), `libklipper.so`, `wl-paste --watch` | El historial propio ya cubre búsqueda/pegado/emoji; Klipper no tiene API D-Bus usable verificada en esta sesión y añadir otro watcher duplicaría memoria/portapapeles. **No portar**; si en el futuro se quiere usar el gestor de KDE, hacerlo solo si se verifica un objeto D-Bus estable y se delega el historial completo, nunca dos historiales en paralelo. | Evita duplicidad y dependencias frágiles. | Ninguno. | — | P0 no portar |
| **Red, Bluetooth y audio** | `modules/bar/Network.qml`, `BluetoothIndicator.qml`, `Volume.qml`, `MicVolume.qml`, `modules/secondmenu/QuickSettingsPanel.qml`, `AudioDeviceMenu.qml`, `WifiNetworkMenu.qml`, `BluetoothDeviceMenu.qml` | Quickshell `Networking`, `Bluetooth`, `Pipewire`; KDE usa los mismos daemons del sistema (NetworkManager, BlueZ, PipeWire/WirePlumber) a través de plasma-nm/plasma-pa/bluedevil | Los applets de KDE son UI, no una API que la shell deba envolver; Quickshell ya habla con los servicios del sistema sin D-Bus en QML. **No duplicar** ni llamar a `org.kde.plasmanetworkmanagement`/applets. Mantener `caparazon-wm` fuera de red/BT/audio. Si se quiere el OSD de KDE en cambios de volumen, evaluarlo aparte; la shell ya tiene su feedback. | Menos procesos y cero acoplamiento a applets. | Ninguno. | — | P0 no portar |
| **Sesión y bloqueo** | [`modules/bar/PowerMenu.qml`](../modules/bar/PowerMenu.qml), [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py) (`logout`), [`modules/secondmenu/SessionService.qml`](../modules/secondmenu/SessionService.qml), [`modules/secondmenu/session.sh`](../modules/secondmenu/session.sh) | `org.kde.Shutdown /Shutdown` (`logout`, `logoutAndReboot`, `logoutAndShutdown`), `org.kde.Solid.PowerManagement /Actions/SuspendSession` (`suspendToRam`), `org.kde.screensaver /ScreenSaver` (`org.freedesktop.ScreenSaver.Lock`); fallback `loginctl`/`systemctl` | `PowerMenu` solo pasa `logout` por CLI; lock/suspend/shutdown/reboot ejecutan `loginctl`/`systemctl` desde QML. `SessionService` usa `loginctl` para duración (correcto, solo lectura). **Cambiar**: añadir comandos al CLI (`lock`, `suspend`, `shutdown`, `reboot` o `session <acción>`) que en KWin llamen a los métodos KDE y en niri/otros usen `loginctl`/`systemctl`; `PowerMenu` solo llama al CLI. El bloqueo/PAM sigue siendo de kscreenlocker. | Flujo de cierre de sesión de KDE (guardar sesión, diálogos, hooks de SteamOS), y cumple la regla QML→CLI. | `org.kde.Shutdown` y `SuspendSession` pueden no existir en sesiones mínimas/niri; siempre fallback; no llamar `logoutAndShutdown`/`logoutAndReboot` en pruebas reales. | M | P1 |
| **Efectos y compositor (blur, overview, transiciones)** | `shell.qml`, [`modules/bar/PowerMenu.qml`](../modules/bar/PowerMenu.qml), [`components/StyledSurface.qml`](../components/StyledSurface.qml), `modules/wallpaper/WallpaperLayer.qml` | `org.kde.KWin /Effects` (activos: `blur`; cargados: `fullscreen`, `dimscreen`, `overview`, `windowview`, `scale`, …), `/Compositor`, `/org/kde/KWin/BlendChanges` | La shell no debe activar/desactivar efectos del usuario por su cuenta (salvo opt-in explícito tipo «modo juego»); su estética es opaca y sin blur salvo el scrim deliberado de `PowerMenu` (`BackgroundEffect.blurRegion`). Para el fondo, las transiciones Ax-Less van en el plugin en curso; `BlendChanges` no es necesario desde QML. | Evita romper efectos del usuario y mantener bajo consumo. | Tocar `Effects` desde la shell puede desconfigurar KWin; no hacerlo por defecto. | — | P0 no portar / P2 diagnóstico opcional |

### 3.4 Solapamientos actuales que conviene resolver (resumen)

1. **`caparazon-wm kde-theme-sync` vs `caparazon-kde-theme`:** son dos sentidos
   distintos con nombres parecidos. El primero (en `caparazon-wm.py`,
   invocado por `IconThemeWatcher`) copia iconos/cursor de KDE a niri y GTK.
   El segundo (`scripts/kde-theme-sync.py`) materializa los temas Caparazón en
   KDE a partir de la paleta de la shell. Documentarlo en la ayuda de ambos
   y no unificarlos en nombre sin un alias de compatibilidad.
   (`scripts/kde-theme-sync.py` es la fuente del `caparazon-kde-theme`.)
2. **`IconThemeWatcher`** mezcla iconos y cursor en una sola decisión de
   reinicio; separar como se indica en §3.1.
3. **`WorkspacesService`** tiene dos fuentes (CLI y caché KDE) y en KDE el
   CLI nunca aporta ocupación; fusionar en el CLI (no en QML) mantiene la
   regla de que el QML no lee el caché de KDE salvo fallback.
4. **`PowerMenu`** mezcla CLI (logout) con `loginctl`/`systemctl` directos
   (resto); unificar por CLI.
5. **`ThemeStyle`/`WallpaperSettings`** y `accent-theme` pueden escribir
   paletas distintas: `paletteSource=accent` usa `colors*.json` de
   `accent-theme` (fuente KDE), `paletteSource=wallpaper` usa
   `colors-wallpaper-*.json` de `scripts/wallpaper.py`. Definir una dirección
   de sincronización (KDE manda en `accent`; shell/fondo manda en
   `wallpaper`) evita bucles al publicar el acento de vuelta a KDE.
6. **`caparazon-kde-theme --sync` manual** frente a la paleta que cambia en
   caliente: automatizar solo `--sync` (no `--apply`) con debounce. El
   `--sync` actual regenera `Caparazón.colors`, temas y las secciones de color
   de `kdeglobals` cuando el esquema activo es `Caparazón`, sin cambiar la
   selección del usuario; el splash y las ventanas usan así la última paleta.

---

## 4. Mapa shell → KDE (qué puede aprovechar KDE de la shell)

Todo mecanismo aquí debe ser invocable sin que QML hable D-Bus: CLI
`caparazon-wm`/`caparazon`, script Python, servicio systemd de usuario o plugin
de Plasma. Los cambios de configuración de KDE se hacen con herramientas
oficiales (`plasma-apply-*`, `kwriteconfig6`) o KConfig atómico, nunca desde
QML.

| Qué aporta la shell | Mecanismo viable (sin D-Bus en QML) | Archivos/CLI concretos | Riesgos | Prioridad |
| --- | --- | --- | --- | --- |
| **Fondo elegido en la shell → wallpaper de KDE** | **Línea en curso:** plugin QML de Plasma `org.caparazon.shell.wallpaper` + transiciones Ax-Less; la shell lo selecciona con `PlasmaShell.setWallpaper(plugin, params, pantalla)` (o configuración del plugin) a través del CLI/script; alternativa nativa `xdg-desktop-portal` `Wallpaper.SetWallpaperURI` (con permiso/diálogo posible) | [`modules/wallpaper/WallpaperLayer.qml`](../modules/wallpaper/WallpaperLayer.qml), [`theme/WallpaperSettings.qml`](../theme/WallpaperSettings.qml), [`modules/wallpaper/WallpaperPanel.qml`](../modules/wallpaper/WallpaperPanel.qml), [`scripts/wallpaper.py`](../scripts/wallpaper.py), [`docs/kde-theme.md`](kde-theme.md); plugin en curso | Doble renderizado si se mantienen capa Quickshell y wallpaper KDE a la vez; bucles de paleta si KDE extrae acento del fondo y la shell vuelve a escribir; formatos vídeo/GIF y multi-monitor; no tocar `plasmashell` desde QML. | **P0/P1 (en curso)** |
| **Paleta/tema KDE sincronizados con la paleta de la shell** | `caparazon-kde-theme --sync` (assets, esquemas `.colors` y secciones de color de `kdeglobals` cuando el esquema activo es `Caparazón`, sin `--apply`) invocado por unidad `systemd.path` o por `WallpaperSettings` tras extraer la paleta del fondo / cambiar de estilo; nunca QML escribiendo archivos directamente | [`scripts/kde-theme-sync.py`](../scripts/kde-theme-sync.py), [`integration/kde/`](../integration/kde/README.md), [`theme/ThemeStyle.qml`](../theme/ThemeStyle.qml), [`theme/WallpaperSettings.qml`](../theme/WallpaperSettings.qml), `~/.cache/caparazon/colors*.json` | Recolorear SVG en cada cambio es caro; KSvg cachea y puede requerir reseleccionar tema; `--sync` conserva la selección del usuario y solo refresca las secciones de color del esquema `Caparazón` activo (el splash y las ventanas usan la última paleta); bucle con `accent-theme` si además se publica acento. | P1/P2 |
| **Acento de KDE desde la shell (opcional)** | CLI `caparazon-kde-theme`/`caparazon-wm theme accent '#rrggbb'` que llame a `plasma-apply-colorscheme --accent-color '#rrggbb'` (herramienta oficial); `org.kde.plasmashell.accentColor.setAccentColor(uint)` existe pero no se verificó el formato y no tiene getter; preferir el CLI | `scripts/kde-theme-sync.py` (nueva opción), `integration/bin/caparazon-cli.py`, `theme/ThemeStyle.qml` (solo disparar Process) | **Bucle con `accent-theme`** (KDE acento → shell paleta → shell acento → …); hacerlo solo con dueño explícito (`paletteSource=wallpaper` o ajuste «KDE sigue a la shell») y guardar el origen. | P2 |
| **Variante claro/oscuro/Perla de KDE** | Elegir `--variant` (`caparazon`, `light` o `perla`) en `caparazon-kde-theme --apply`/`--sync` según `ThemeStyle.style`/perfil claro; sigue siendo decisión del usuario aplicar o no | `scripts/kde-theme-sync.py` (`VARIANT_ORDER`), `integration/kde/look-and-feel/*`, `theme/ThemeStyle.qml` | El usuario puede querer tema KDE distinto al de la shell; no cambiar `LookAndFeelPackage` automáticamente. | P2 |
| **No molestar (DND) y «Mantener despierto»** | CLI `caparazon dnd [on/off/toggle]` que escriba `quick.json` con `state_store.py save-quick` (atómico, preservando `keepAwake`); la shell ya recarga `quick.json` con `FileView watchChanges`; atajo global KDE mediante `.desktop` + `kglobalshortcutsrc` (mecanismo de `install.sh`) | [`modules/notifications/state_store.py`](../modules/notifications/state_store.py), `shell.qml` (`quickStateFile`, `setQuickStateValues`), [`integration/bin/caparazon-cli.py`](../integration/bin/caparazon-cli.py), [`install.sh`](../install.sh) | No hay API D-Bus pública de DND en KDE 6.7.3 verificada; no prometer sincronización con el applet de Plasma. Si la shell no es dueña de notificaciones, DND local no afectaría a otro daemon. | P1/P2 |
| **Notificaciones e historial** | Ya es dueña de `org.freedesktop.Notifications` en este host; no hay un bus KDE para «publicar historial»; el historial es de la shell (`notifications.json`). Si se quiere integración, un CLI `caparazon notifications list/clear` que use `state_store.py` | `shell.qml`, [`modules/notifications/state_store.py`](../modules/notifications/state_store.py), `modules/secondmenu/NotificationHistory.qml` | Conflictos de dueño si Plasma vuelve a activar su applet; capacidades de Quickshell; no duplicar historial en KDE. | P2 (dueño P0) |
| **Controles multimedia** | Ya se consumen MPRIS estándar; KDE Connect/teclas multimedia de KDE ya ven los mismos reproductores. No hace falta publicar nada más | `modules/secondmenu/MusicPanel.qml`, `modules/bar/MediaChip.qml`, `modules/dock/MusicWidget.qml` (Quickshell `Mpris`) | Ninguno; no crear un MPRIS de la shell ni un puente KDE. | P0 mantener |
| **Atajos globales para acciones de la shell** | Añadir `.desktop` con `X-KDE-GlobalAccel-CommandShortcut=true` y Exec `quickshell … ipc call …` o `caparazon …`; `install.sh` escribe `[services][<id>.desktop]` en `kglobalshortcutsrc` y libera conflictos con `org.kde.kglobalaccel` | [`integration/shortcuts/`](../integration/shortcuts/caparazon-menu.desktop.in), [`install.sh`](../install.sh), `shell.qml` (`IpcHandler menu/menu2/power`) | Elegir teclas sin pisar Meta/Lock/Overview de KDE; refrescar `kbuildsycoca6`; limpiar atajos legacy al desinstalar. | P2 |
| **Lanzador / menú central** | `.desktop` `net.local.caparazon-menu.desktop` con Exec `caparazon-shell-ipc menu toggle` y atajo Meta; el wrapper acepta `abrir/cerrar/alternar` y `open/close/toggle`. No hace falta plugin de KRunner. Opcional: entrada visible para abrir «Caparazón Menu» desde KRunner/Ajustes | `integration/shortcuts/caparazon-menu.desktop.in`, `integration/bin/caparazon-shell-ipc.sh` | No duplicar búsqueda ni indexado de KRunner/Baloo. | P2 (opcional) |
| **Sesión: bloquear, suspender, apagar, reiniciar, cerrar sesión** | Añadir comandos a `caparazon-wm` (`session lock/suspend/shutdown/reboot`, o subcomandos) que en KWin llamen a `org.kde.screensaver /ScreenSaver org.freedesktop.ScreenSaver.Lock`, `SuspendSession.suspendToRam`, `org.kde.Shutdown.logoutAndShutdown/logoutAndReboot`; en niri/otros `loginctl`/`systemctl`; `PowerMenu.qml` solo llama al CLI | [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py), [`modules/bar/PowerMenu.qml`](../modules/bar/PowerMenu.qml), [`tests/test_compositor_port.py`](../tests/test_compositor_port.py) | Métodos KDE pueden no existir en sesiones mínimas; fallback obligatorio; no ejecutar en tests reales. Respetar kscreenlocker/PAM (no reimplementar bloqueo). | P1 |
| **Brillo desde la shell actualizado en KDE** | El mismo backend KDE de §3.3: la shell llama a `caparazon-wm brightness --set` y el CLI usa `org.kde.ScreenBrightness`/PowerDevil en KWin; KDE recibe el cambio y puede mostrar su OSD/actualizar su estado | `integration/bin/caparazon-wm.py`, `modules/secondmenu/QuickSettingsPanel.qml` | Ver §3.3 (flags, multi-display, fallback sysfs). | P1 |
| **Perfil energético desde la shell** | Ya llama a `steamosctl` (SteamOS) o `PowerProfile` de Solid/PPD; KDE no necesita otro canal. No inventar señal D-Bus de rendimiento en `org.kde.Solid.PowerManagement` que no esté verificada | `integration/bin/caparazon-wm.py`, `modules/bar/PowerProfile.qml`, `QuickSettingsPanel.qml` | `Solid.currentProfile()` es AC/Battery; no usarlo como perfil de rendimiento. | P2 (mantener) |
| **Tema de ventana / forma / decoración** | El tema KDE ya tiene variantes Caparazón/Claro/Perla y Aurorae redondeado; opcional P2: mapear `Theme.roundness`/perfil a radios Colloid o esquema de decoración, y `lightSurface` a variante clara; requiere generar/actualizar assets GPL de Colloid y no debe romper los esquemas activos | `scripts/kde-theme-sync.py`, `integration/kde/`, `theme/ThemeStyle.qml`, `theme/StyleProfiles.js` | Complejidad de assets/versiones Plasma; no pisar la preferencia de decoración del usuario; probar en XDG temporal. | P2 |
| **Estados de barra/dock y layout** | No hay nada que empujar a KDE: KWin ya respeta las zonas exclusivas/máscaras de las capas Wayland de Quickshell. No crear configuración de paneles Plasma ni `plasma-org.kde.plasma.desktop-appletsrc` | `modules/bar/Bar.qml`, `modules/dock/Dock.qml`, `theme/ShellLayout.qml` | Escribir appletsrc desde la shell rompería la propiedad del escritorio y sería frágil. | P0 no hacer |
| **Temas de apps GTK/Qt/Kvantum** | En Plasma, KDE/accent-theme son dueños de la apariencia de apps Qt/KDE; `caparazon-wm app-theme` es solo niri (`detect_compositor() != "niri"` → error). No llevar `app-theme` a Plasma ni duplicar plantillas | `integration/bin/caparazon-wm.py` (`app_theme_*`), `install.sh` (accent-theme), `integration/theme/app-theme/` | Duplicaría la cadena KDE/Kvantum y podría pisar `kdeglobals`; mantener la integración existente de `accent-theme` en Plasma. | P0 no portar |
| **Splash / marca Caparazón en KDE** | Ya está en `integration/kde/look-and-feel/org.caparazon.shell*/contents/splash/Splash.qml` con el sello de marca; se materializa al instalar/sincronizar. No añadir un splash de Quickshell en paralelo | `integration/kde/look-and-feel/`, `scripts/kde-theme-sync.py` | KSplash de Plasma es el dueño; evitar duplicar animaciones. | P0 mantener |

---

## 5. Duplicidades y cosas que NO conviene portar

| Pieza de KDE | Dueño correcto | Qué NO hacer en Caparazón | Motivo |
| --- | --- | --- | --- |
| Panel, barra, dock y applets de Plasma (task manager, pager, kickoff, system tray UI) | Caparazón Shell como UI de escritorio; KDE como compositor/servicios | No incrustar applets de Plasma dentro de QML ni mantener un panel de Plasma en paralelo. La bandeja se consume por `StatusNotifier` estándar (`Quickshell.Services.SystemTray`). | Duplicaría UI y consumo; el host ya usa Caparazón como barra/dock. |
| Daemon y applet de notificaciones de Plasma, historial y DND de Plasma | Caparazón Shell en este host (propietario actual de `org.freedesktop.Notifications`) | No registrar un segundo `NotificationServer` ni intentar sincronizar DND con un D-Bus de KDE inexistente; si se activa el applet de Plasma, decidir un solo dueño. | Solo puede haber un dueño del nombre D-Bus; dos historiales duplican datos y notificaciones. |
| Klipper / portapapeles de Plasma | Caparazón Shell (`ClipboardHistoryService` + `wl-paste`) | No añadir Klipper ni un segundo watcher de portapapeles; no depender de `org.kde.klipper` en 6.7.3. | Objeto D-Bus no expuesto en el host; ya existe historial con búsqueda y pegado. |
| KRunner / Baloo / indexado de aplicaciones | Caparazón Shell (`AppMenu`); KRunner sigue disponible para el usuario si lo abre | No integrar KRunner como motor de búsqueda de AppMenu ni añadir Baloo como dependencia. | Baloo deshabilitado en SteamOS/host; API de consulta no apta para UI externa; duplicaría índice y memoria. |
| Motor de fondos: capa Quickshell + wallpaper KDE a la vez | El plugin de Plasma `org.caparazon.shell.wallpaper` (en curso) para Plasma; `WallpaperLayer` para niri/otros o formatos no soportados | No mantener dos decodificadores de vídeo/GIF en la misma sesión Plasma ni dos extracciones de paleta en conflicto; no llamar `setWallpaper` desde QML. | Duplica GPU/RAM y compite por el fondo; en SteamOS/ROG Ally el ahorro importa. |
| Bloqueo de pantalla, PAM, kscreenlocker, agente polkit | KDE (`kscreenlocker`, `ksshaskpass`, polkit-kde) | No implementar autenticación/PAM ni un lockscreen QML; solo pedir `Lock` por CLI y respetar el bloqueo de KDE. | Seguridad/sesión; la shell no debe tocar credenciales ni `/usr`. |
| PowerDevil / UPower como gestor de energía y batería | KDE PowerDevil + UPower (daemons del sistema) | No escribir `powerdevilrc`/perfiles de PowerDevil ni crear un daemon de batería; la shell solo presenta UPower (Quickshell) y avisos propios; los comandos de suspensión/perfil van por CLI. | Duplicaría política de energía y podría desconectar el OSD/hardware keys de KDE. |
| KScreen / configuración de monitores y escala de salida | KDE System Settings/KScreen en Plasma | No escribir `kwinoutputconfig.json` ni `kscreen-doctor` setters en KDE; `MonitorsPanel` sigue solo niri. La escala de UI de la shell (`scale.env`) es independiente de la escala de salida. | Evita romper multi-monitor, VRR, HDR y escalado Wayland desde dos sitios. |
| Efectos KWin (blur, overview, dimscreen, transiciones de ventanas) | KWin | No cargar/descargar/togglear efectos por defecto desde la shell; el blur del scrim de `PowerMenu` es una superficie propia de Quickshell, no un efecto de KWin. No depender de `BlendChanges` para transiciones de fondo en curso. | Los efectos son preferencia del usuario y pueden afectar rendimiento en SteamOS. |
| KDE PIM/Akonadi/KOrganizer/calendario | Caparazón Shell (`gcal.py`/iCal) | No añadir Akonadi/KDE PIM como dependencia ni esperar daemons PIM en SteamOS. | No instalados en el host; coste enorme para el beneficio. |
| Plasma NetworkManager / plasma-pa / Bluedevil como API | Quickshell `Networking`, `Pipewire`, `Bluetooth` sobre los mismos daemons del sistema | No envolver applets de KDE ni abrir una segunda vía D-Bus para red/BT/audio. | Los applets son UI, no API estable; duplicaría estado. |
| Portal XDG `GlobalShortcuts`/permisos para la shell nativa | KGlobalAccel + `.desktop` `X-KDE-GlobalAccel-CommandShortcut` | No migrar los atajos nativos al portal (sesiones/diálogos/permisos) ni usar portales con `parent_window` sin UX definida. | El mecanismo nativo ya funciona y no pide confirmaciones. |
| `caparazon-wm app-theme` en Plasma | Cadena KDE/accent-theme/Kvantum en Plasma | No ampliar `app-theme` a KWin ni escribir GTK/Qt/Kvantum desde la shell en Plasma; ya está resuelto por KDE/accent-theme. | Duplicaría temas y podría pisar `kdeglobals`. |
| Tema de apps de KDE / widget style Breeze o Kvantum | KDE/KPackage + `accent-theme` | No forzar un `widgetStyle` distinto desde la shell (el host ya tiene `QT_STYLE_OVERRIDE=kvantum` en el servicio); no tocar `kdeglobals` salvo `caparazon-kde-theme --apply` explícito. | Propiedad del usuario; el tema Caparazón ya define `widgetStyle=Breeze` como base. |
| Auto estilo por hora de KDE (KnightTime) | Caparazón Shell `ThemeStyle.autoStyle` (hoy) | No introducir una dependencia de `org.kde.NightTime` para el estilo de la shell; si se usa KnightTime, sería una fuente de claro/oscuro opcional y explícita, no un requisito. | Duplicaría la programación de la shell; el esquema de datos de KnightTime no está verificado en el host. |

---

## 6. Hoja de ruta priorizada con quick wins y criterios de aceptación

Los IDs se ordenan por valor/riesgo; no implican que haya que implementarlos
todos ya. Cada uno debe entrar con tests en `tmp_path`/binarios falsos y sin
levantar la shell real.

### P1 — Quick wins

#### QW1. `workspaces` de KDE con ocupación y foco del puente

> **Estado:** implementado en esta ronda en `caparazon-wm.py` (`workspaces_state_kwin`) y cubierto por `tests/test_caparazon_wm.py` (fusión con `bootId` válido y descarte de caché obsoleto).

- **Archivos:** [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py)
  (`workspaces_state_kwin`), pruebas
  [`tests/test_caparazon_wm.py`](../tests/test_caparazon_wm.py),
  [`tests/test_workspaces_service_cli.py`](../tests/test_workspaces_service_cli.py);
  sin cambios en QML.
- **Qué hacer:** en KWin, además de leer `VirtualDesktopManager`, leer
  `~/.cache/ezku-desktops.json` (validando `bootId` con
  `current_boot_id()`) o `org.ezku.Desktops /Desktops GetState` y rellenar
  `occupied`, `occupiedPerOutput`, `perOutput`, `focusedScreen` y, si encaja,
  `perOutputDesktops`; para niri no tocar el camino actual. No meter el
  archivo de caché como dependencia obligatoria: si falta o el `bootId` no
  coincide, dejar los campos vacíos como hoy. Alternativa limpia: leer el
  JSON del caché directamente en el CLI (ya es el dueño del shape de
  `windows`), no en QML.
- **Aceptación:** en el host `caparazon-wm workspaces` muestra los 4
  escritorios ocupados y `focusedScreen=DP-2` cuando el puente está activo;
  con `bootId` viejo o sin puente devuelve vacío sin error; `desktops` y
  `current` siguen saliendo de KWin; test nuevo con `HOME`/`XDG_CACHE_HOME`
  temporal y fixture de caché; `test_workspaces_kwin_wraps_virtual_desktop_manager`
  y `test_workspaces_service_cli.py` siguen pasando.

#### QW2. `caparazon-wm icon-theme` consciente de KDE

> **Estado:** implementado en esta ronda en `icon_theme_state` leyendo `kdeglobals [Icons] Theme` fuera de niri, con respaldo al config de niri; cubierto por `tests/test_caparazon_wm.py`.

- **Archivos:** [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py)
  (`icon_theme_state`), [`modules/icons/IconResolver.qml`](../modules/icons/IconResolver.qml)
  (opcional para orden de dock), [`integration/bin/caparazon-cli.py`](../integration/bin/caparazon-cli.py)
  (`cmd_doctor`), pruebas [`tests/test_caparazon_wm.py`](../tests/test_caparazon_wm.py),
  [`tests/test_icon_theme_session.py`](../tests/test_icon_theme_session.py).
- **Qué hacer:** si `detect_compositor() != "niri"`, leer
  `~/.config/kdeglobals [Icons] Theme` con `kreadconfig6` (o el parser INI
  que ya existe para `kde_theme_sync`) y devolver `current`, `configured`,
  `search` (cadena de herencia) y `themes`; si no hay clave, mantener
  fallback `Papirus-Dark`. En niri, sin cambios. Opcionalmente, para el
  dock, usar el tema KDE como primera preferencia **solo si** pertenece a la
  lista de temas rectangulares permitidos (`Papirus*`, `breeze*`, `Adwaita`,
  `oxygen`, `hicolor`) y conservar el orden actual como respaldo.
- **Aceptación:** con un `kdeglobals` temporal `[Icons] Theme=breeze`, el
  CLI devuelve `breeze` y su orden de herencia; con niri y config actual,
  todos los tests de iconos existentes pasan; `caparazon doctor` informa el
  tema real en KDE. No reiniciar la shell en este cambio.

#### QW3. Cambio de cursor sin reiniciar la shell

> **Estado:** implementado en esta ronda (`IconTheme.cursorDecision` + `IconThemeWatcher.qml`: el cambio de cursor sólo ejecuta `caparazon-wm kde-theme-sync` sin relanzar la shell); cubierto por `tests/test_icon_theme.py` y `tests/test_icon_theme_watcher.py`.

- **Archivos:** [`modules/icons/IconTheme.js`](../modules/icons/IconTheme.js),
  [`modules/icons/IconThemeWatcher.qml`](../modules/icons/IconThemeWatcher.qml),
  [`tests/support/icon_theme_harness.js`](../tests/support/icon_theme_harness.js),
  [`tests/test_icon_theme_watcher.py`](../tests/test_icon_theme_watcher.py),
  [`tests/test_icon_theme.py`](../tests/test_icon_theme.py) si aplica.
- **Qué hacer:** añadir una decisión específica de cursor
  (`cursorDecision` o parámetro `restartOnChange=false`) que actualice el
  valor observado y devuelva `restart:false`; `applyCursor` debe llamar solo
  a `syncTheme` (`caparazon-wm kde-theme-sync`) sin `requestRestart`. El
  cambio de `[Icons]` mantiene `themeDecision` y el reinicio actual.
- **Aceptación:** arnés node comprueba que un cambio de cursor no pide
  reinicio y que un cambio de icono sí; `test_icon_theme_watcher.py` sigue
  encontrando `IconTheme.cursorTheme`, `kde-theme-sync` y el orden
  sincronización→reinicio para iconos; en el host, cambiar el cursor en
  Preferencias no reinicia `caparazon-shell.service`.

#### QW4. Sesión de `PowerMenu` por CLI y D-Bus de KDE

- **Archivos:** [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py)
  (nuevos subcomandos `lock`/`suspend`/`shutdown`/`reboot` o `session`),
  [`modules/bar/PowerMenu.qml`](../modules/bar/PowerMenu.qml)
  (`runAction`), [`tests/test_compositor_port.py`](../tests/test_compositor_port.py),
  [`tests/test_caparazon_wm.py`](../tests/test_caparazon_wm.py).
- **Qué hacer:**
  - KWin: `lock` → `qdbus6 org.kde.screensaver /ScreenSaver org.freedesktop.ScreenSaver.Lock`;
    `suspend` → `qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/SuspendSession org.kde.Solid.PowerManagement.Actions.SuspendSession.suspendToRam`;
    `logout` → `org.kde.Shutdown.logout` (ya existe);
    `reboot` → `org.kde.Shutdown.logoutAndReboot`;
    `shutdown` → `org.kde.Shutdown.logoutAndShutdown`.
  - niri/otros: `loginctl lock-session`, `systemctl suspend|reboot|poweroff`,
    `caparazon-wm logout` actual (niri quit).
  - `PowerMenu.qml` debe ejecutar siempre `["caparazon-wm", …]` o
    `Quickshell.execDetached(["caparazon-wm", …])`; sin `loginctl` ni
    `systemctl` en QML.
- **Aceptación:** `PowerMenu.qml` no contiene `loginctl`/`systemctl`; test de
  contrato confirma que las cinco acciones pasan por CLI; pruebas con
  `qdbus6` falso registran los métodos exactos y confirmar que no se invoca
  `org.kde.Shutdown` cuando el compositor es niri; fallback niri conservado.
  QA manual: bloquear muestra kscreenlocker; suspender/reiniciar usan el
  flujo de sesión de KDE (no ejecutar en automatizado).

#### QW5. Backend KDE de brillo con fallback

- **Archivos:** [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py)
  (`brightness_state`, `brightness_apply`, `_ddc_*`, `_sysfs_*`),
  [`tests/test_caparazon_wm.py`](../tests/test_caparazon_wm.py),
  [`modules/secondmenu/QuickSettingsPanel.qml`](../modules/secondmenu/QuickSettingsPanel.qml)
  (sin cambios de protocolo).
- **Qué hacer:** en KWin y si `org.kde.ScreenBrightness` responde con un
  display utilizable (priorizar `IsInternal=true` o el display con
  `Label`), leer `Brightness`/`MaxBrightness` y escribir con
  `SetBrightnessWithContext(valor, flags, contexto)` o `SetBrightness`
  (verificar `flags` empíricamente antes de fijarlo; si no se puede, usar
  `PowerDevil BrightnessControl` como segundo intento). Si no hay servicio,
  mantener sysfs (SteamOS/Rog Ally) y luego DDC/CI. Cachear la detección de
  backend por proceso; evitar consultar D-Bus desde QML.
- **Aceptación:** con `qdbus6`/`busctl` falsos, el CLI lee y escribe el valor
  esperado y convierte porcentaje↔escala `MaxBrightness`; sin servicio KDE
  los tests actuales de sysfs/DDC pasan sin cambios; en host, el slider y
  las teclas de brillo de KDE parten del mismo valor y el cambio se refleja
  en el OSD/estado de KDE (comprobación manual). No usar `sudo` ni
  `/sys` si KDE responde.

#### QW6. `fullscreen` en el puente KWin y pausa de fondos animados

- **Archivos:** [`integration/kwin/ezkudesktops/contents/code/main.js`](../integration/kwin/ezkudesktops/contents/code/main.js),
  [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py)
  (`windows_state_kwin` / contrato del puente),
  [`modules/corners/ScreenCorners.qml`](../modules/corners/ScreenCorners.qml),
  [`modules/wallpaper/WallpaperLayer.qml`](../modules/wallpaper/WallpaperLayer.qml),
  [`modules/bar/BarSmartHide.js`](../modules/bar/BarSmartHide.js),
  [`modules/dock/DockSmartHide.js`](../modules/dock/DockSmartHide.js),
  pruebas [`tests/test_kwin_windows_cli.py`](../tests/test_kwin_windows_cli.py),
  [`tests/test_smart_hide_windows.py`](../tests/test_smart_hide_windows.py),
  [`tests/test_boot_cache_freshness.py`](../tests/test_boot_cache_freshness.py).
- **Qué hacer:** añadir `fullscreen: c.fullScreen === true` (y evaluar
  `maximized`) a `windowRecords()`; conectar `fullScreenChanged` (y
  `maximizedChanged` si se añade) a `push`; conservar el fallback geométrico
  actual en `ScreenCorners` y smart-hide para cachés antiguos. En
  `WallpaperLayer`, pausar vídeo y Ken Burns mientras haya `fullscreen` en
  la pantalla activa (o marcar el estado para que el panel lo decida);
  actualizar tests de contrato del puente (el script KWin no se ejecuta en
  pytest; comprobar claves y, si se puede, harness node puro).
- **Aceptación:** `caparazon-wm windows` incluye `fullscreen` booleano por
  ventana; una ventana a pantalla completa en KWin hace que las esquinas se
  oculten por el flag (sin depender de la heurística) y que el vídeo de fondo
  se pause; al salir vuelve a reproducirse; sin el flag el comportamiento
  actual se mantiene. QA manual en host con una app fullscreen.

### P2 — Mejoras siguientes

#### QW7. Luz nocturna: estado vivo por D-Bus y respeto al modo programado

- **Archivos:** [`integration/bin/caparazon-wm.py`](../integration/bin/caparazon-wm.py)
  (`_nightlight_state_kde`, `_nightlight_apply_kde`, `_nightlight_off_kde`),
  [`modules/secondmenu/QuickSettingsPanel.qml`](../modules/secondmenu/QuickSettingsPanel.qml),
  [`tests/test_caparazon_wm.py`](../tests/test_caparazon_wm.py) (tests KDE
  existentes alrededor de línea 2397).
- **Qué hacer:** en `_nightlight_state_kde`, leer primero
  `org.kde.KWin.NightLight` (`enabled`, `running`, `inhibited`, `daylight`,
  `targetTemperature`, `currentTemperature`) con `qdbus6`/`busctl` y caer a
  `kreadconfig6` si falla; el JSON puede mantener las claves actuales y
  añadir las nuevas sin romper contrato. Al aplicar un nivel, si el `Mode`
  actual de KWin no es constante (modo programado), no forzarlo sin aviso:
  o bien solo encender/apagar respetando el modo, o avisar en el panel. Al
  apagar, conservar la restauración actual de `Mode`/`NightTemperature` y
  forzar `Active=false`.
- **Aceptación:** tests con `qdbus6` falso devuelven `enabled`/`temperature`/
  `level` correctos; los tests actuales de escritura con `kwriteconfig6`
  falso siguen pasando; en host la tile refleja `enabled=false` y
  temperatura objetivo 4000 y, tras activar, `running`/`currentTemperature`
  reales; apagar deja `Active=false` en KWin.

#### QW8. `caparazon dnd` + atajo global KDE

- **Archivos:** [`integration/bin/caparazon-cli.py`](../integration/bin/caparazon-cli.py),
  [`modules/notifications/state_store.py`](../modules/notifications/state_store.py),
  `shell.qml` (`quickStateFile`), [`install.sh`](../install.sh),
  [`tests/test_caparazon_cli.py`](../tests/test_caparazon_cli.py),
  [`tests/test_quick_state_hot_reload.py`](../tests/test_quick_state_hot_reload.py),
  [`tests/test_notification_persistence.py`](../tests/test_notification_persistence.py).
- **Qué hacer:** añadir `caparazon dnd [on/off/toggle]` que lea/escriba
  `quick.json` con `state_store.py` (preservar `keepAwake` y claves futuras,
  escritura atómica); la shell ya lo recarga en caliente sin escribir de
  vuelta. Opcional: `.desktop` `net.local.caparazon-dnd.desktop` + entrada en
  `kglobalshortcutsrc` mediante el mismo `install.sh`, o documentar que se
  puede asignar en Preferencias → Atajos.
- **Aceptación:** CLI devuelve estado JSON y alterna `doNotDisturb` sin tocar
  `keepAwake`; test de `shell.qml`/`state_store` confirma hot reload;
  `caparazon doctor` o `caparazon status` puede mostrar DND si se añade; atajo
  aparece en KDE sin reiniciar sesión tras `kbuildsycoca6`/reinicio de
  KWin (documentar el requisito como ya hace `refresh_shortcut_hint`).

#### QW9. Sincronización automática `caparazon-kde-theme --sync`

- **Archivos:** [`scripts/kde-theme-sync.py`](../scripts/kde-theme-sync.py),
  [`integration/systemd/`](../integration/systemd/caparazon-shell.service.in),
  [`install.sh`](../install.sh), [`tests/test_kde_theme.py`](../tests/test_kde_theme.py),
  [`tests/test_kde_theme_sync.py`](../tests/test_kde_theme_sync.py).
- **Qué hacer:** preferentemente una unidad de usuario
  `caparazon-kde-theme.path` (WatchPaths `%h/.cache/caparazon` y
  `%h/.config/caparazon/style.json`) + `.service` `Type=oneshot` que ejecute
  `caparazon-kde-theme --sync` con debounce natural de systemd.path, o un
  hook desde el CLI tras extraer paleta; nunca `--apply` automático ni
  escritura de `kdeglobals`/selección del tema. `--sync` debe ser idempotente
  y no tocar archivos si la paleta no cambió (hash/mtime).
- **Aceptación:** test en XDG temporal: cambiar `colors.json`/`style.json`
  regenera `Caparazón.colors`, `desktoptheme/caparazon` y Aurorae; `kdeglobals`
  conserva claves y tema activo; no se ejecutan `plasma-apply-*` ni
  `kwriteconfig6`; dos ejecuciones seguidas no reescriben innecesariamente
  (o el test tolera contenido idéntico); `--apply` sigue siendo explícito.

#### QW10. Diagnóstico KDE en `caparazon doctor` (solo lectura)

- **Archivos:** [`integration/bin/caparazon-cli.py`](../integration/bin/caparazon-cli.py)
  (`cmd_doctor`), [`tests/test_caparazon_cli.py`](../tests/test_caparazon_cli.py),
  [`tests/test_kde_theme_sync.py`](../tests/test_kde_theme_sync.py).
- **Qué hacer:** comprobaciones opcionales con `qdbus6`/`kreadconfig6`
  (binarios falsos en tests):
  - dueño de `org.freedesktop.Notifications` (`GetServerInformation`), avisar
    si no es la shell/quickshell o si hay dos intentos;
  - `caparazon-wm icon-theme` frente a `kdeglobals [Icons] Theme` (tras QW2);
  - tema Caparazón instalado (`$XDG_DATA_HOME/plasma/look-and-feel/org.caparazon.shell.desktop`)
    y si `accent-theme.service` está activo;
  - disponibilidad de `org.kde.KWin.NightLight`,
    `org.kde.ScreenBrightness` y `org.kde.Solid.PowerManagement.Actions.PowerProfile`
    (con aviso informativo, sin error si falta: SteamOS no tiene PPD).
- **Aceptación:** salida `--json` con checks `ok`/`warning` estables;
  ningún comando mutante; en el host informa tema KDE activo, notificaciones
  en `quickshell`, backend energético `steamos` y disponibilidad de
  NightLight/ScreenBrightness.

#### QW11. Cierre de la línea de wallpaper con plugin de Plasma (coordinado con el otro agente)

> **Estado:** implementado en esta ronda: plugin `org.caparazon.shell.wallpaper`, sincronizador `scripts/kde-wallpaper-sync.py`, integración con `WallpaperSettings.qml` y `kde-theme-sync.py`, con tests en `tests/test_wallpaper_kde.py` y `tests/test_kde_theme.py`.

- **Archivos (previstos/coordinados):** plugin `org.caparazon.shell.wallpaper`
  (en curso), [`modules/wallpaper/WallpaperPanel.qml`](../modules/wallpaper/WallpaperPanel.qml),
  [`theme/WallpaperSettings.qml`](../theme/WallpaperSettings.qml),
  [`scripts/wallpaper.py`](../scripts/wallpaper.py), CLI,
  [`tests/test_wallpaper_qml.py`](../tests/test_wallpaper_qml.py),
  [`tests/test_wallpaper_backend.py`](../tests/test_wallpaper_backend.py).
- **Qué comprobar al integrarlo:** que en Plasma se use una sola vía de
  renderizado (plugin) y no dos decodificadores; que la selección se haga
  por CLI/Proceso atómico, nunca D-Bus desde QML; que «Usar fondo de KDE»
  desactive el plugin/capa propia de forma reversible; que la extracción de
  paleta no entre en bucle con KDE/accent-theme; que los formatos que el
  plugin no soporte (si los hay) caigan a `WallpaperLayer` con aviso; que
  las pruebas existentes de `WallpaperLogic.js`/`WallpaperSettings` sigan en
  verde.
- **Aceptación:** contrato de UI/CLI y plugin; prueba en `tmp_path` de la
  decisión de fallback; QA visual manual del usuario (no automatizado).

#### QW12. Tono y flexibilidad (opcional)

- **Acento shell→KDE (`P2`):** si se desea que KDE siga a la paleta del
  fondo de la shell, ofrecer un ajuste explícito «KDE sigue a la shell» y
  aplicar `plasma-apply-colorscheme --accent-color '#rrggbb'` por CLI con
  guarda de origen para no pelear con `accent-theme`; pruebas con
  `plasma-apply-colorscheme` falso y XDG temporal; documentar que en
  `paletteSource=accent` manda KDE y en `paletteSource=wallpaper` manda la
  shell.
- **Variante claro/oscuro/Perla y forma (`P2`):** mapear `ThemeStyle.style`
  / `lightSurface` a `--variant` y, si se decide, `Theme.roundness` a los
  radios/materialización de Colloid; siempre opt-in y sin pisar la
  selección de tema del usuario.

### Pruebas y contratos sugeridos (transversales)

- **CLI (`pytest` con binarios falsos):** extender
  [`tests/test_caparazon_wm.py`](../tests/test_caparazon_wm.py) con fixtures
  para `org.ezku.Desktops`/caché, `kdeglobals`, `qdbus6`/`busctl` de
  ScreenBrightness/NightLight/SuspendSession/Shutdown/ScreenSaver y
  `icon-theme` KDE; usar `tmp_path` y `HOME`/`XDG_*` temporales (nunca el
  host).
- **Contratos QML:** mantener
  [`tests/test_compositor_port.py`](../tests/test_compositor_port.py)
  (sin D-Bus/KWin/kscreen en QML), [`tests/test_workspaces_service_cli.py`](../tests/test_workspaces_service_cli.py),
  [`tests/test_icon_theme_session.py`](../tests/test_icon_theme_session.py),
  [`tests/test_icon_theme_watcher.py`](../tests/test_icon_theme_watcher.py),
  [`tests/test_quick_state_hot_reload.py`](../tests/test_quick_state_hot_reload.py),
  [`tests/test_smart_hide_windows.py`](../tests/test_smart_hide_windows.py),
  [`tests/test_wallpaper_qml.py`](../tests/test_wallpaper_qml.py).
- **Harnesses JS/Node:** [`tests/support/icon_theme_harness.js`](../tests/support/icon_theme_harness.js)
  para la decisión icono/cursor; añadir casos de `fullscreen` a los
  escenarios puros de `BarSmartHide`/`DockSmartHide` si se toca su firma.
- **KDE theme:** [`tests/test_kde_theme.py`](../tests/test_kde_theme.py) y
  [`tests/test_kde_theme_sync.py`](../tests/test_kde_theme_sync.py) para
  `--sync` automático y `--print-config`; no convertir `--apply` en
  automático.
- **Prohibiciones contractuales sencillas:** `grep` de `org.kde.`,
  `qdbus6`, `busctl`, `kscreen`, `loginctl`, `systemctl`, `kwriteconfig6`,
  `kreadconfig6` dentro de QML de paneles; `grep` de `sudo` y de escrituras a
  `/usr`, `/etc`, `/opt` en scripts nuevos.
- **QA manual (usuario):** bloquear/suspender/reiniciar con KDE; brillo con
  OSD; cambio de cursor vs icono; fullscreen con vídeo de fondo; cambio de
  fondo en KDE y coherencia con el Greeter; luz nocturna con modo
  programado; cambio de paleta con `caparazon-kde-theme --sync`. El QA visual
  lo hace el usuario; no se mueve ratón ni se capturan pantallas sin
  permiso.

---

## 7. Verificación realizada y limitaciones

### 7.1 Comandos de solo lectura ejecutados

En el host, mediante `flatpak-spawn --host bash -lc '…'` (sin `sudo` y sin
herramientas que escriban):

- Versiones y paquetes: `plasmashell --version`, `kwin_wayland --version`,
  `/etc/os-release`, `pacman -Qq` filtrado por `plasma*`, `kf6*`, `kwin*`,
  `powerdevil`, `kscreen`, `kglobalaccel`, `kconnect`, `krunner`, `baloo`,
  `spectacle`, `xcursor`/temas; `command -v` de `qdbus6`, `gdbus`, `busctl`,
  `kreadconfig6`, `kwriteconfig6`, `kscreen-doctor`, `plasma-apply-*`,
  `steamosctl`, `ddcutil`, `wlsunset`, `wl-paste`.
- D-Bus (lectura/introspección): `busctl --user list`, `busctl --user tree`,
  `qdbus6 <servicio> <ruta>` para `org.kde.KWin` (`/KWin`, `/VirtualDesktopManager`,
  `/Layouts`, `/Scripting`, `/Effects`, `/Compositor`, `/Plugins`, `/Session`,
  `/org/kde/KWin/NightLight`, `/org/kde/KWin/ScreenShot2`,
  `/org/kde/KWin/BlendChanges`, `/WindowsRunner`), `org.kde.plasmashell`
  (`/PlasmaShell`, `/org/kde/osdService`), `org.kde.plasmashell.accentColor`,
  `org.kde.Solid.PowerManagement` (`/org/kde/Solid/PowerManagement`,
  `/Actions/BrightnessControl`, `/Actions/SuspendSession`, `/Actions/ScreenBrightnessControl`,
  `/Actions/HandleButtonEvents`), `org.kde.ScreenBrightness` (`display0`),
  `org.kde.Shutdown`, `org.kde.screensaver` y `org.freedesktop.ScreenSaver`,
  `org.kde.ksmserver`, `org.kde.kglobalaccel`, `org.kde.klipper`,
  `org.kde.NightTime`, `org.kde.KScreen`, `org.kde.ActivityManager`,
  `org.kde.krunner`, `org.freedesktop.Notifications` (propietario,
  `GetServerInformation`, `GetCapabilities`), `org.kde.StatusNotifierWatcher`,
  `org.ezku.Desktops` (`GetState`), `org.freedesktop.portal.Desktop`
  (`gdbus introspect`, sólo interfaz y `Settings.ReadAll` de
  `org.freedesktop.appearance`). `busctl --user status` para dueños de
  `org.freedesktop.Notifications`, `org.kde.plasmashell.accentColor`,
  `org.kde.ScreenBrightness` y `org.kde.klipper`.
- Propiedades/lecturas: `busctl --user get-property` para `ScreenBrightness`,
  `NightLight` y `Effects`; `kreadconfig6` y lectura directa de
  `~/.config/{kdeglobals,kwinrc,plasmarc,kscreenlockerrc,powerdevilrc,kglobalshortcutsrc,plasmanotifyrc}`
  y `~/.local/share/{plasma,color-schemes}`; `systemctl --user
  list-unit-files`/`status accent-theme.service`/`cat caparazon-shell.service`;
  `ps`/`pgrep`; `loginctl show-session`; `kscreen-doctor --json -o` (parseo
  con Python para extraer `name/priority/scale`); lectura de
  `~/.cache/ezku-desktops.json`; lectura de archivos de
  `~/.config/caparazon/` (`quick.json`, `wallpaper.json`, `scale.env`).
- CLI de producción en modo lectura: `caparazon-wm detect`, `active-output`,
  `primary-output`, `workspaces`, `windows`, `power-profile`, `brightness`,
  `nightlight`, `icon-theme`.
- Repositorio: lecturas de `AGENTS.md`, `DESIGN.md`, `docs/style-references.md`,
  `docs/caparazon-style-audit.md`, `docs/kde-theme.md`, `shell.qml`,
  `modules/**`, `theme/**`, `integration/**`, `scripts/**`, `install.sh` y
  tests de contrato; búsquedas `grep`/`find` y `test -f` de enlaces
  relativos. No se ejecutó la suite completa de pytest ni Quickshell real en
  esta tarea (los tests citados son el contrato existente que debe
  conservarse; no se modificaron).

### 7.2 Hallazgos concretos del host (resumen)

- **Sesión:** SteamOS, Wayland, `Desktop=KDE`; Plasma/KWin 6.7.3; Caparazón
  Shell activo bajo systemd de usuario con `QT_QPA_PLATFORMTHEME=kde`,
  `QT_STYLE_OVERRIDE=kvantum`, `QT_SCALE_FACTOR=1.25`.
- **Notificaciones:** propietario `quickshell`; servidor `quickshell` 1.2;
  capacidades `body`, `actions`, `icon-static`; `plasmashell` no es dueño.
- **Tema:** activo `Caparazón`/`org.caparazon.shell.desktop`, Plasma `caparazon`,
  decoración Aurorae `Caparazón`, iconos `Papirus-Dark`, sonidos `COSMIC`,
  acento `AccentColor=113,79,158`, `accentColorFromWallpaper=true`; temas
  Caparazón instalados en `~/.local/share`; `caparazon-kde-theme` existe pero no
  se llama automáticamente (solo `install.sh` y docs lo referencian).
- **Puente KWin:** `ezkudesktops` cargado; daemon activo; caché con 4
  escritorios, `occupied` con 4 IDs, `perOutput` para `eDP-1` y `DP-2`,
  `focusedScreen=DP-2`; `caparazon-wm workspaces` devuelve `occupied=[]`,
  `perOutput={}`, `focusedScreen=""`. `caparazon-wm windows` sí devuelve
  ventanas y appIds reales.
- **Energía/brillo/luz nocturna:** `Solid.PowerManagement.currentProfile()=AC`,
  `isActionSupported("PowerProfile")=false`; `steamosctl` da
  `performance`/`balanced`/`low-power`; `power-profile` del CLI usa backend
  `steamos`. Brillo: sysfs `amdgpu_bl0` 65535/65535 (100 %) frente a
  `ScreenBrightness`/PowerDevil 4904/10000; `ScreenBrightness` reporta
  `display0` interno, `Label="Pantalla integrada"`. NightLight: `kwinrc`
  `Active=false`, `NightTemperature=4000`; D-Bus `enabled=false`,
  `running=false`, `targetTemperature=4000`, `currentTemperature=6500`,
  `daylight=true`, `available=true`; `mode=0`.
- **Pantallas:** `kscreen-doctor --json -o`: `DP-2` prioridad 1 escala 1,
  `eDP-1` prioridad 2 escala 1; `active-output`/`primary-output` = `DP-2`.
- **Efectos KWin:** activos `["blur"]`; cargados 30, incluidos `fullscreen`,
  `dimscreen`, `overview`, `blur`, `windowview`, `scale`, `highlightwindow`.
- **Atajos:** `net.local.caparazon-menu.desktop` → `Meta` con Exec
  `caparazon-shell-ipc menu toggle`, copia en `~/.local/share/kglobalaccel`
  ejecutable (755) y con shebang, y registro KGlobalAccel con flags 6
  (`SetPresent` + `NoAutoloading`); lanzador plasmashell en `Alt+F1`; el
  instalador limpia `net.local.quickshell-2.desktop` y legados
  `net.local.caparazon-*`.
- **Puertos/otros:** portales XDG activos con `Wallpaper`, `GlobalShortcuts`
  v2, `Notification`, `Settings`, `PowerProfileMonitor`, `GameMode`, etc.;
  Klipper sin objeto; KRunner/Baloo instalados con `kde-baloo.service`
  deshabilitado; paquetes PIM ausentes.

### 7.3 Limitaciones

- **Foto estática y solo lectura:** los valores de D-Bus pueden cambiar; no
  se ejecutaron escrituras (`plasma-apply-*`, `kwriteconfig6`, setters D-Bus,
  portales, systemd restart, instaladores) ni la shell/Plasmashell completos.
  Las APIs de escritura se describen por introspección y por el código del
  repo, no por prueba de efecto.
- **`org.kde.ScreenBrightness.SetBrightness`:** se conoce la firma
  `(int, uint flags)` por introspección, pero no el significado de `flags`
  (no hay XML de interfaz instalado en el host); validarlo antes de
  implementar QW5. Tampoco se verificó el efecto de `killWindow`/
  `queryWindowInfo` ni de `PlasmaShell.setWallpaper`/`evaluateScript`.
- **Klipper:** el nombre existe pero el objeto no está expuesto en esta
  sesión; no se afirma que sea imposible en otras configuraciones de
  Plasma 6.7.3, solo que no es una API utilizable/verificada aquí.
- **NightTime:** solo se introspeccionó `Manager`; no se llamó a
  `Subscribe` ni se conoce el esquema de `Refreshed` en esta versión.
- **Tema KDE:** la recarga visual de SVG en Plasmashell/KWin y el posible
  cache de KSvg ya están documentados como limitación en
  [`docs/kde-theme.md`](kde-theme.md); no se validó visualmente.
- **Plugin de wallpaper `org.caparazon.shell.wallpaper`:** es trabajo en curso
  de otro agente; no se revisó su implementación ni se instaló en el host.
  Las recomendaciones de §4/§6 para esa línea son de integración y
  coordinación, no una descripción de código ya presente.
- **Árbol de trabajo concurrente:** había cambios sin commit de otros
  agentes durante esta lectura; algunos archivos/contratos pueden haber
  cambiado después. Este documento solo escribe
  `docs/kde-shell-integration.md`; no se tocó código, assets, tests,
  configuración del host ni git.

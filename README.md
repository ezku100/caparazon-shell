# Caparazón Shell

![Licencia GPL-3.0](https://img.shields.io/badge/licencia-GPL--3.0-blue)
![KDE Plasma 6 · Wayland](https://img.shields.io/badge/KDE_Plasma-6_%C2%B7_Wayland-1d99f3)
![Quickshell 0.3+](https://img.shields.io/badge/Quickshell-0.3%2B-41cd52)
![Niri: Alpha](https://img.shields.io/badge/Niri-Alpha-orange)

**Una shell de escritorio moderna basada en QuickShell para KDE Plasma, diseñada
para ofrecer una experiencia visual unificada, dinámica y lista para utilizar,
sin reemplazar el escritorio Plasma.**

<!--
  CAPTURA PRINCIPAL (pendiente de subir):
  docs/screenshots/01-escritorio.png
  Escritorio completo en KDE Plasma: barra flotante arriba, dock abajo,
  fondo de escritorio y el estilo de color Material activo.
  Formato PNG, resolución nativa (máx. 3840 px de ancho), sin datos personales.
  Para publicarla, descomenta la línea siguiente:

![Escritorio de Caparazón Shell en KDE Plasma: barra flotante y dock](docs/screenshots/01-escritorio.png)
-->

---

## Índice

1. [¿Qué es Caparazón Shell?](#1-qué-es-caparazón-shell)
2. [Filosofía y objetivos](#2-filosofía-y-objetivos)
3. [Características](#3-características)
4. [Galería de capturas](#4-galería-de-capturas)
5. [Compatibilidad](#5-compatibilidad)
6. [Requisitos y dependencias](#6-requisitos-y-dependencias)
7. [Instalación](#7-instalación)
8. [Personalización y configuración](#8-personalización-y-configuración)
9. [Actualización y mantenimiento](#9-actualización-y-mantenimiento)
10. [Caparazón Shell for Niri — Alpha](#10-caparazón-shell-for-niri--alpha)
11. [Para desarrolladores](#11-para-desarrolladores)
12. [Licencia](#12-licencia)

---

## 1. ¿Qué es Caparazón Shell?

Caparazón Shell es una capa de interfaz escrita en QML con
[Quickshell](https://github.com/quickshell-mirror/quickshell) que integra en un
solo proyecto lo que normalmente exige horas de configuración suelta: barra
flotante, dock con agrupación de ventanas, menú central de aplicaciones,
menú secundario con paneles (calendario, música, monitor del sistema, ajustes
rápidos y configuración), notificaciones, tema dinámico Material 3 y
herramientas de sistema.

Caparazón Shell **no sustituye KDE Plasma**: convive con él y lo aprovecha.
El escritorio, el gestor de ventanas KWin, los servicios de Plasma
(energía, pantallas, atajos globales, acento de color) siguen siendo de
Plasma; Caparazón aporta una interfaz coherente por encima, con sus propias
animaciones y elementos visuales que funcionan como parte de una misma
experiencia.

El objetivo es sencillo: que un usuario instale, reinicie la sesión y tenga un
escritorio moderno y completo sin configurar widget a widget, panel a panel ni
tema a tema.

## 2. Filosofía y objetivos

- **Complementaria, no sustituta.** Caparazón no reemplaza Plasma: es una capa
  de interfaz que se apoya en sus capacidades, servicios y funcionalidades.
  La shell no habla con KWin por su cuenta: todo pasa por `caparazon-wm`, un
  único punto de contacto con el compositor.
- **Experiencia unificada.** Barra, dock, menús, avisos y paneles comparten
  tokens de diseño, animaciones y comportamiento. Nada se siente pegado.
- **Dinámica por defecto.** La paleta Material 3 se genera desde el color de
  acento de KDE y se recarga en caliente: cambiar el acento repinta la shell
  al instante, sin reiniciar nada.
- **Lista para usar.** Un instalador deja la shell arrancando con la sesión,
  registra el atajo global, instala el tema dinámico y comprueba que la paleta
  generada está completa antes de darte por bien servido.
- **Honestidad técnica.** Cada dependencia está documentada, incluidas las que
  solo hacen falta para una funcionalidad concreta. Nada de descubrir a
  posteriori que falta una herramienta.

## 3. Características

### Barra flotante

- Nace del borde superior (o inferior) con curvas cóncavas, sombra difusa y un
  88 % del ancho del monitor; se adapta sola a pantallas estrechas.
- Reloj con calendario, avisos efímeros de notificaciones y de cambio de
  canción, bandeja del sistema plegable (con estado recordado), pager de
  escritorios virtuales en números kanji, icono y nombre de la app enfocada,
  anillos de CPU/RAM/GPU/swap/red con tooltips, selector de perfil energético,
  estado de red y Bluetooth, y control de volumen.
- Posición configurable: arriba o abajo, por monitor.

### Smart Dock

- Apps ancladas y ventanas abiertas agrupadas por aplicación, con contador de
  instancias y menú contextual al clic derecho: abrir nueva ventana,
  anclar/desanclar y las acciones del `.desktop`.
- Un clic enfoca la ventana; el siguiente la minimiza; si estaba minimizada la
  restaura.
- Oculto por defecto: sale al acercar el puntero al borde donde vive y se
  esconde al salir. Puede pasarse a **anclado** (siempre visible, reservando
  franja) desde Configs.
- Vive en cualquiera de los cuatro bordes; en los laterales pasa a columna con
  la tarjeta de música compacta.

### Menú central de aplicaciones

- Buscador con categorías, historial de uso, emojis y búsqueda de archivos.
- Navegable con flechas y `Enter`; `Esc` cierra o limpia.
- Clic derecho sobre una app: menú flotante con acciones, **anclar al dock** y
  **ocultar app** (`Ctrl+H` la trae de vuelta).
- Historial del portapapeles integrado.
- Atajo global: la tecla **Meta** lo abre y lo cierra.

### Menú secundario y ajustes rápidos

Un segundo panel con pestañas (clic en el reloj o atajo) que incluye:

- **Calendario**: eventos de Google Calendar en solo lectura vía dirección
  iCal secreta (sin OAuth), con recurrencias, caché sin conexión y historial
  de notificaciones.
- **Música**: carátula, título, artista y controles del reproductor MPRIS
  activo; cambio de reproductor con la rueda; modo compacto con vinilo y
  espectro de audio en vivo.
- **Monitor del sistema**: gráficas históricas de CPU/RAM/GPU/swap/red,
  temperatura y modelo de CPU.
- **Configs de Caparazón Shell**: escala de la interfaz, estilos de color,
  posiciones de barra y dock, opciones de música, actualizaciones y más.
- **Ajustes rápidos**: Wi-Fi, Bluetooth, dispositivos de audio, brillo de
  monitores externos, luz nocturna, capturas de pantalla, grabación de
  pantalla, perfil energético, tarjeta de perfil con clima y frase del día,
  "no molestar" y "mantener despierto".

### Tema dinámico Material 3

- La paleta sale del acento de KDE mediante
  [matugen](https://github.com/WillPower3309/matugen) y el motor
  [`accent-theme`](https://github.com/ezku100/accent-theme), y se recarga en
  caliente.
- Cinco estilos de color listos para usar: **Material**, **OLED**, **Perla**
  (claro), **Ghost** y **Mamba Negra**; se cambian en vivo desde Configs.
- Tintado coherente de iconos según la superficie de cada estilo.

### Notificaciones y sonido

- La shell es el servidor de notificaciones (`org.freedesktop.Notifications`):
  los avisos aparecen como chip junto al reloj y se van solos.
- Historial de notificaciones persistente en el panel de calendario.
- Sonidos de evento con los temas de sonido estándar de KDE (XDG sound theme),
  con interruptor y volumen propios para las notificaciones.

### Integración con el sistema

- **Energía**: perfil de energía (ahorro/equilibrado/rendimiento) con la rueda
  sobre el chip de batería; usa Solid de KDE en Plasma y
  power-profiles-daemon en niri.
- **Pantallas**: monitor principal, ajustes de monitores (niri), brillo de
  monitores externos vía DDC/CI y luz nocturna.
- **Ventanas**: enfocar, minimizar, restaurar, mover entre escritorios y
  estilos de ventana según el compositor.
- **Escritorios virtuales**: pager por pantalla con halo del activo y marca de
  ocupados.
- **Multi-monitor**: barra y dock por pantalla, con interruptores
  independientes para principal y secundarios.
- **Sesión**: bloquear, cerrar sesión, reiniciar y apagar desde el menú de
  sesión, con despedida en japonés letra a letra antes de ejecutar.

### Herramientas incluidas

- `caparazon-wm`: CLI único de contacto con el compositor (KWin o niri), que
  también expone subcomandos para diagnósticos y scripts.
- Actualizador integrado con aviso visual y actualización en caliente.
- Guardián del render que reinicia la shell si el driver gráfico pierde el
  contexto GL, y un script de reparación del arranque.
- Control por IPC de los menús desde la terminal o atajos.

## 4. Galería de capturas

> **Nota**: la galería está en preparación. Las capturas se añadirán en
> `docs/screenshots/`; los espacios quedan reservados abajo.

<!--
  CAPTURAS PENDIENTES — subirlas a docs/screenshots/ y descomentar cada bloque.
  Especificación común: PNG, estilo de color Material (oscuro), sin datos
  personales visibles, resolución nativa (máx. 3840 px de ancho).

  01-escritorio.png        Escritorio completo (Plasma): barra + dock + fondo.
  02-menu-central.png      Menú central abierto con el buscador y categorías.
  03-dock-contextual.png   Dock con menú contextual de una app agrupada.
  04-ajustes-rapidos.png   Panel de ajustes rápidos (Wi-Fi, audio, brillo…).
  05-calendario.png        Panel de calendario con eventos de Google.
  06-musica.png            Panel de música en modo compacto con espectro.
  07-monitor-sistema.png   Monitor del sistema con las gráficas históricas.
  08-configs.png           Panel "Configs de Caparazón Shell" (estilos/escala).
  09-menu-sesion.png       Menú de sesión con la despedida en japonés.
  10-niri.png              Escritorio completo en la sesión niri (Alpha).

![Escritorio completo](docs/screenshots/01-escritorio.png)
![Menú central de aplicaciones](docs/screenshots/02-menu-central.png)
![Dock con menú contextual](docs/screenshots/03-dock-contextual.png)
![Panel de ajustes rápidos](docs/screenshots/04-ajustes-rapidos.png)
![Panel de calendario](docs/screenshots/05-calendario.png)
![Panel de música](docs/screenshots/06-musica.png)
![Monitor del sistema](docs/screenshots/07-monitor-sistema.png)
![Panel de configuración](docs/screenshots/08-configs.png)
![Menú de sesión](docs/screenshots/09-menu-sesion.png)
![Sesión niri](docs/screenshots/10-niri.png)
-->

## 5. Compatibilidad

Caparazón Shell tiene **dos implementaciones** dentro del mismo proyecto:

| Implementación | Compositor | Estado |
| --- | --- | --- |
| Caparazón Shell para KDE Plasma | KWin (Plasma 6, Wayland) | **Principal** |
| Caparazón Shell for Niri | niri ≥ 26.04 | **Alpha** (en desarrollo) |

Distribuciones de referencia (base APT):

| Distribución | Base | KDE Plasma | Niri |
| --- | --- | --- | --- |
| [Soplos Linux](https://soploslinux.com/) (Tyson) | Debian Testing | Probada | Probada |
| Otras Debian Testing con Plasma 6 | Debian Testing | Potencialmente compatible | Potencialmente compatible |
| [PikaOS](https://www.pikaos.com/) 4 | Debian Sid | Probada | Probada |
| Otras Debian Sid con Plasma 6 | Debian Sid | Potencialmente compatible | Potencialmente compatible |
| [Kubuntu 26.10](https://kubuntu.org/) | Ubuntu 26.10 | Probada | Probada |
| Otras Ubuntu 26.10 con Plasma 6 | Ubuntu 26.10 | Potencialmente compatible | Potencialmente compatible |

- **Probada** significa que la shell se instala y ejecuta en esa base tal
  como documenta este README.
- **Potencialmente compatible** significa que la base cumple los requisitos
  (Qt 6, Quickshell 0.3+, Plasma 6 o niri 26.04) pero no se ha verificado de
  primera mano: revísalos antes de instalar.

Plasma 6 se exige porque la integración usa KWin sobre Wayland, KGlobalAccel,
Solid y kscreen. Versiones anteriores de Plasma o sesiones X11 no están
soportadas.

## 6. Requisitos y dependencias

Auditoría completa de lo que Caparazón Shell necesita. Cada herramienta indica
el paquete APT que la aporta y para qué se usa exactamente dentro del proyecto
(verificado en el código).

### Requisitos previos

- **KDE Plasma 6 sobre Wayland** (implementación principal) o **niri ≥ 26.04**
  (implementación Alpha). No funciona en sesiones X11.
- **Quickshell 0.3 o superior**: el motor que ejecuta la shell.
- Arquitectura x86_64 (la que usan los paquetes externos referenciados).

### Dependencias principales

Necesarias para ejecutar correctamente la shell en cualquier implementación.

| Herramienta | Paquete APT | Para qué se usa en Caparazón |
| --- | --- | --- |
| `quickshell` | `quickshell` | Motor QML: ejecuta toda la shell |
| Módulos QML de Qt | `qml6-module-qtquick-effects`, `qml6-module-qtquick-layouts`, `qml6-module-qtquick-shapes` | Efectos (`MultiEffect`, sombras y cristal), layouts y formas (`Shape` del dock). `quickshell` **no** los arrastra como dependencia |
| `python3` | `python3` | Calendario de Google (`gcal.py`), espectro (`spectrumfeed.py`), historial de portapapeles, demonio de escritorios |
| `bash` / `coreutils` / `sed` / `awk` | ya presentes en cualquier sistema | Scripts internos (lanzador, monitor de recursos, lanzamiento de apps) |
| Fuentes del tema | `fonts-noto-core` (Noto Sans Display, Noto Serif) y `fonts-noto-cjk` (Noto Sans CJK JP) | Tipografía de la interfaz y kanjis del pager y despedidas |

### Dependencias funcionales

Sin ellas la shell arranca, pero la funcionalidad asociada no trabaja. Si
quieres la experiencia completa, instálalas todas.

| Herramienta | Paquete APT | Funcionalidad que habilita | Implementación |
| --- | --- | --- | --- |
| `qdbus6` | `qdbus-qt6` | Perfil energético con Solid, cierre de sesión, arranque del puente de escritorios | Plasma (y detección en niri) |
| `dbus-monitor` | `dbus-bin` | Vigilancia de cambios de escritorios para el puente KWin | Ambas |
| `gdbus` | `libglib2.0-bin` | Acciones de ventana de KWin y aplicación del atajo global en caliente | Plasma |
| `kscreen-doctor` | `libkscreen-bin` | Monitor principal y estado de pantallas | Plasma |
| `kreadconfig6` / `kwriteconfig6` | `libkf6config-bin` | Lectura del acento y tema de KDE, sincronización de temas, luz nocturna de KWin | Plasma (y sincronía en niri) |
| `kbuildsycoca6` | `libkf6service-bin` | Refresco de la caché de apps tras registrar el atajo; snippet de arranque de niri | Ambas |
| `wl-paste` | `wl-clipboard` | Historial del portapapeles (`wl-paste --watch`) | Ambas |
| `matugen` | `matugen` (repo de Dux Labs en Debian/Ubuntu; ver [Instalación](#7-instalación)) | Genera las paletas Material 3 del tema dinámico | Plasma (motor `accent-theme`); en niri la shell usa su paleta de reserva |
| `inotifywait` | `inotify-tools` | Vigilante del motor de tema `accent-theme` | Plasma |
| `flock` | `util-linux` | Bloqueo del actualizador y del escritor del historial | Ambas |
| `git` | `git` | Clonar/actualizar el motor `accent-theme` y el propio actualizador | Ambas |
| `python3-dateutil` | `python3-dateutil` | Expansión de recurrencias del calendario (reglas semanales/mensuales, `EXDATE`) | Ambas |
| `python3-gi` | `python3-gi` | Demonio de escritorios (`ezku-desktops-daemon.py` usa PyGObject/GLib) | Ambas |
| `curl` | `curl` | Clima (Open-Meteo) y geolocalización por IP en el panel de perfil | Ambas |
| `cava` | `cava` | Espectro de audio del modo compacto de Música (`spectrumfeed.py` lee su FIFO) | Ambas |
| `mpv` | `mpv` | Sonidos de notificación y eventos (temas de sonido XDG/KDE) | Ambas |
| `ddcutil` | `ddcutil` | Brillo de monitores externos por DDC/CI | Ambas |
| `flatpak` | `flatpak` | Grabación de pantalla: `caparazon-wm` lanza GPU Screen Recorder desde Flathub (`flatpak install flathub com.dec05eba.gpu_screen_recorder`) | Ambas |
| `playerctl` | `playerctl` | Teclas multimedia (`XF86AudioPlay/Next/Prev`) del bloque `binds` de niri | Niri |
| `powerprofilesctl` | `power-profiles-daemon` | Perfil energético cuando la sesión no es Plasma | Niri (en Plasma lo lleva Solid) |
| `wlsunset` | `wlsunset` | Luz nocturna fuera de KWin | Niri |
| `xdg-user-dir` | `xdg-user-dirs` | Carpetas de destino de grabaciones y capturas | Ambas |
| `spectacle` | `kde-spectacle` | Capturas de pantalla (en niri se usa la captura nativa del compositor) | Plasma (incluido en Plasma; instala solo si tu sesión es mínima) |

### Dependencias de integración

Componentes que comunican la shell con KDE Plasma, KWin y los servicios del
escritorio.

| Componente | Paquete APT | Para qué |
| --- | --- | --- |
| KWin + Plasma 6 | `plasma-workspace` (sesión Plasma) | Compositor, KGlobalAccel (atajo global `Meta`), servicios de energía, acento de color |
| `kwin` scripting | incluido en KWin | Scripts `KWinActiveTitle.js`, `KWinWindowAction.js` y `ezkudesktops` que publica ventanas, escritorios y acciones |
| Polkit agent de KDE | `polkit-kde-agent-1` | Diálogos de autenticación con el estilo de Plasma (el dotfile de niri arranca `plasma-polkit-agent.service`) |
| PipeWire + WirePlumber | `pipewire`, `wireplumber` | Audio: medidores de volumen, dispositivos, audio de la grabación |
| NetworkManager | `network-manager` | Panel de red y Wi-Fi de la shell (`Quickshell.Networking`) |
| BlueZ | `bluez` | Panel de Bluetooth (`Quickshell.Bluetooth`) |
| Portales XDG | Plasma: `xdg-desktop-portal-kde` (incluido) · Niri: `xdg-desktop-portal-gnome` | Selector de archivos, impresión, capturas y permisos de las apps |

### Dependencias opcionales

Únicamente para funciones concretas que puedes no necesitar.

| Herramienta | Paquete APT | Función opcional |
| --- | --- | --- |
| `wtype` | `wtype` (no está en Debian; alternativa abajo) | Pegar el emoji elegido directamente en la app enfocada (niri expone el protocolo de teclado virtual). Sin él (o sin la alternativa), el emoji queda copiado al portapapeles |
| `ydotool` | `ydotool` | Alternativa a `wtype` para pegar el emoji en KWin, que no expone ese protocolo |
| `steam`, `dolphin`, `flatpak`/Zen Browser, `waydroid` | según app | Anclajes de ejemplo del dock por defecto; el dock funciona con cualquier `.desktop` |
| `xdg-desktop-portal-gnome` + `gnome-keyring` | mismos paquetes | Portal de escritorio y llavero en sesiones niri (ver [sección Niri](#10-caparazón-shell-for-niri--alpha)) |
| `waywallen-layer-shell` | binario externo (release) | Fondo de pantalla animado de Waywallen en niri (ver [sección Niri](#10-caparazón-shell-for-niri--alpha)) |

> **Nota**: `wtype` no tiene paquete en Debian/Ubuntu. En niri se puede
> instalar desde el repositorio de tu distribución o compilarlo
> ([wtype en GitHub](https://github.com/atx/wtype)); si no está, la shell
> degrada con elegancia (el emoji se copia al portapapeles).

## 7. Instalación

Este apartado documenta la instalación de la **implementación principal:
KDE Plasma**. La implementación para niri es independiente y tiene requisitos
propios: ver [Caparazón Shell for Niri — Alpha](#10-caparazón-shell-for-niri--alpha).

### 7.1 Repositorios de paquetes necesarios

Dos piezas no están (o no en la versión requerida) en todas las bases, y se
obtienen del **repositorio de Dux Labs** (la comunidad de DMS, que mantiene
builds de `quickshell` y `matugen` para Debian, Ubuntu y derivadas):

- **Debian Testing / Sid** (Soplos, PikaOS y derivadas): canal OBS
  `home:duxlabs-dev:dux-repo`. En Debian Testing `quickshell` ya está en los
  repositorios oficiales; `matugen` sale de este canal. En PikaOS los paquetes
  están en los repositorios propios de PikaOS, no hace falta añadir nada.
- **Ubuntu 26.10 / Kubuntu 26.10**: PPA `ppa:duxlabs/dux-repo` (publica
  `quickshell` y `matugen`, entre otros, para 26.04 y 26.10).

La grabación de pantalla usa **GPU Screen Recorder** desde Flathub
(`com.dec05eba.gpu_screen_recorder`), así que hace falta Flathub configurado.

### 7.2 Preparar la base: Debian Testing (Soplos Linux y derivadas)

```bash
# 1) Repositorio de Dux Labs (aporta matugen)
sudo install -dm755 /etc/apt/keyrings
curl -fsSL https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Testing/Release.key \
  | gpg --dearmor | sudo tee /etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg >/dev/null
echo 'deb [signed-by=/etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg] https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Testing/ /' \
  | sudo tee /etc/apt/sources.list.d/dux-repo.list

# 2) Flathub (grabación de pantalla)
sudo apt install -y flatpak
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

# 3) Todo lo que necesita Caparazón Shell en KDE Plasma
sudo apt update
sudo apt install -y \
  quickshell \
  qml6-module-qtquick-effects qml6-module-qtquick-layouts qml6-module-qtquick-shapes \
  qdbus-qt6 dbus-bin libglib2.0-bin libkscreen-bin libkf6config-bin libkf6service-bin \
  wl-clipboard python3 python3-dateutil python3-gi matugen \
  inotify-tools util-linux git curl xdg-utils xdg-user-dirs procps \
  ddcutil cava mpv flatpak \
  network-manager bluez pipewire wireplumber \
  fonts-noto-core fonts-noto-cjk

# 4) Grabadora de pantalla (Flatpak)
flatpak install -y flathub com.dec05eba.gpu_screen_recorder
```

Notas para esta base:

- KWin, `plasma-workspace`, `kde-spectacle` y el portal de Plasma ya vienen
  con el escritorio: no hace falta añadirlos.
- `network-manager`, `bluez`, `pipewire` y `wireplumber` también vienen con
  Plasma; se listan porque una instalación mínima de KDE puede no traerlos.
- **No instales `power-profiles-daemon`**: en Plasma el perfil energético lo
  lleva el powerdevil de KDE, y tener los dos motores puede pelear por el
  governor de la CPU. Ese paquete solo hace falta en la sesión niri (ver
  [sección 10](#10-caparazón-shell-for-niri--alpha)).

### 7.3 Preparar la base: Debian Sid (PikaOS y derivadas)

PikaOS trae `quickshell` y `matugen` en sus propios repositorios. Si tu base
es Debian Sid pura (u otra derivada sin esos paquetes), añade el canal OBS de
Dux Labs para `Debian_Unstable`:

```bash
# 1) Repositorio de Dux Labs (aporta matugen)
sudo install -dm755 /etc/apt/keyrings
curl -fsSL https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Unstable/Release.key \
  | gpg --dearmor | sudo tee /etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg >/dev/null
echo 'deb [signed-by=/etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg] https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Unstable/ /' \
  | sudo tee /etc/apt/sources.list.d/dux-repo.list

# 2) Flathub (grabación de pantalla)
sudo apt install -y flatpak
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

# 3) Todo lo que necesita Caparazón Shell en KDE Plasma
sudo apt update
sudo apt install -y \
  quickshell \
  qml6-module-qtquick-effects qml6-module-qtquick-layouts qml6-module-qtquick-shapes \
  qdbus-qt6 dbus-bin libglib2.0-bin libkscreen-bin libkf6config-bin libkf6service-bin \
  wl-clipboard python3 python3-dateutil python3-gi matugen \
  inotify-tools util-linux git curl xdg-utils xdg-user-dirs procps \
  ddcutil cava mpv flatpak \
  network-manager bluez pipewire wireplumber \
  fonts-noto-core fonts-noto-cjk

# 4) Grabadora de pantalla (Flatpak)
flatpak install -y flathub com.dec05eba.gpu_screen_recorder
```

En PikaOS el mismo `apt install` funciona con los nombres indicados; si algún
paquete viniera ya de los repos de PikaOS, apt lo resolverá sin conflicto.

### 7.4 Preparar la base: Ubuntu 26.10 (Kubuntu 26.10 y derivadas)

Probada sobre Kubuntu 26.10 con KDE Plasma y con la sesión niri de la
[sección 10](#10-caparazón-shell-for-niri--alpha).

```bash
# 1) PPA de Dux Labs (aporta quickshell y matugen; soporta 26.04 y 26.10)
sudo add-apt-repository -y ppa:duxlabs/dux-repo

# 2) Flathub (grabación de pantalla)
sudo apt install -y flatpak
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

# 3) Todo lo que necesita Caparazón Shell en KDE Plasma
sudo apt update
sudo apt install -y \
  quickshell \
  qml6-module-qtquick-effects qml6-module-qtquick-layouts qml6-module-qtquick-shapes \
  qdbus-qt6 dbus-bin libglib2.0-bin libkscreen-bin libkf6config-bin libkf6service-bin \
  wl-clipboard python3 python3-dateutil python3-gi matugen \
  inotify-tools util-linux git curl xdg-utils xdg-user-dirs procps \
  ddcutil cava mpv flatpak \
  network-manager bluez pipewire wireplumber \
  fonts-noto-core fonts-noto-cjk

# 4) Grabadora de pantalla (Flatpak)
flatpak install -y flathub com.dec05eba.gpu_screen_recorder
```

Notas para esta base:

- La grabadora va **vía Flatpak**: Caparazón lanza siempre
  `flatpak run com.dec05eba.gpu_screen_recorder`, así que el paso 4 es el que
  importa (existe también el paquete `gpu-screen-recorder` en `universe`, pero
  no lo usa la shell).
- `kde-spectacle` viene con Kubuntu; si tu instalación de Plasma es mínima,
  añádelo al comando.

### 7.5 Instalar Caparazón Shell

Con los requisitos listos, la instalación es un solo comando:

```bash
git clone https://github.com/ezku100/caparazon-shell.git
cd caparazon-shell
./install.sh
```

**Qué hace el instalador** (inspección de `install.sh`):

1. Comprueba dependencias críticas (`quickshell`, `python3-dateutil`) y se
   detiene indicando el comando `apt` exacto si falta algo.
2. Copia la shell a `~/.config/quickshell/caparazon` (o reutiliza una copia
   existente si el arranque automático ya apunta a ella, por ejemplo tu clon).
3. Instala el **servicio de systemd de usuario** `caparazon-shell.service`,
   que arranca la shell con la sesión y la mantiene reiniciándola si cae.
   El lanzador (`scripts/caparazon-shell`) aplica la escala configurada y el
   entorno de sesión que systemd no hereda.
4. Instala el **puente de escritorios** en `~/.local/bin` (`caparazon-wm`,
   `caparazon-shell-ipc`, `caparazon-shell-path`, guardián, actualizador,
   demonio `ezku-desktops`) y el script de KWin `ezkudesktops`.
5. Registra el **atajo global**: un lanzador de servicio de KDE con la tecla
   **Meta**, anotado en `~/.config/kglobalshortcutsrc` (libera el `Meta` de
   plasmashell moviéndolo a `Alt+F1`). En niri no toca nada: los atajos están
   en el bloque `binds` del dotfile.
6. Conecta el **tema dinámico**: clona el motor
   [`accent-theme`](https://github.com/ezku100/accent-theme), registra las
   plantillas de la shell (los cinco estilos de color), genera las paletas y
   **valida** que contienen todos los tokens; si falta alguno, falla diciendo
   cuál. En niri se salta el motor y la shell usa su paleta Material de
   reserva.
7. Pregunta antes de copiar el **dotfile de niri** (solo si
   `~/.config/niri/config.kdl` no existe; nunca pisa una config propia). Si
   solo vas a usar **KDE Plasma**, responde `n`: el dotfile es de la
   implementación de niri y no hace falta para Plasma.
8. Instala el **actualizador** automático y deja la configuración en
   `~/.config/caparazon/update.conf`.

Opciones:

```bash
./install.sh                # instala (pregunta antes de copiar el dotfile de niri)
./install.sh -y             # instala sin preguntar (acepta el dotfile de niri)
CAPARAZON_ASSUME_YES=1 ./install.sh   # equivalente, para instalaciones no interactivas
./install.sh desinstalar    # quita todo lo que instaló
./install.sh help           # ayuda
```

Variables de entorno útiles: `CAPARAZON_COMPOSITOR=kde|niri` fuerza la
detección de la sesión, y `ACCENT_THEME_REPO`/`ACCENT_THEME_SOURCE` permiten
apuntar a otro motor de tema.

Al terminar, el instalador te indica cómo probarla al momento:

```bash
quickshell -p ~/.config/quickshell/caparazon
```

En el siguiente inicio de sesión arranca sola (servicio de systemd
`caparazon-shell.service`). Si instalaste con la sesión ya abierta en Plasma,
reinicia KWin (o cierra y abre la sesión) para que recoja el atajo global.

### 7.6 Solución de problemas

- **La shell no aparece tras reiniciar.** Ejecuta el script de reparación desde
  el clon; arregla permisos del lanzador, reescribe el servicio apuntando a la
  carpeta actual, recarga systemd y reinicia la shell dejando el informe en
  `~/caparazon-repair.log`:

  ```bash
  bash scripts/caparazon-repair
  ```

- **Ver el estado y los logs.**

  ```bash
  systemctl --user status caparazon-shell.service
  journalctl --user -u caparazon-shell.service -f
  ```

- **El servicio quedó bloqueado** por fallos repetidos ("start request repeated
  too quickly"): `systemctl --user reset-failed caparazon-shell.service` y
  vuelve a arrancarlo.

- **No hay iconos.** En Plasma, revisa que el tema de iconos de KDE esté
  instalado. En niri, la shell usa `CAPARAZON_ICON_THEME` del config de niri;
  instala `papirus-icon-theme` o elige otro tema desde Configs → *Iconos*.

- **Falta una función concreta** (espectro, grabación, sonidos, brillo de
  monitor externo…): revisa la tabla de
  [dependencias funcionales](#dependencias-funcionales); cada fila dice qué
  herramienta habilita qué.

## 8. Personalización y configuración

Casi todo se ajusta desde la propia shell, en **Configs de Caparazón Shell**
(kanji 猫) del menú secundario. Los archivos que la shell escribe son JSON
legibles en `~/.config/caparazon/`:

| Archivo | Contenido |
| --- | --- |
| `display.json` | Posición de barra (`barPosition`) y dock (`dockPosition`), qué pantallas muestran barra y dock, barra anclada |
| `dock.json` | Dock anclado (`dockPinned`) y apps ancladas |
| `hidden-apps.json` | Apps ocultas del menú (`Ctrl+H` las muestra) |
| `tray.json` | Bandeja plegada o desplegada |
| `style.json` | Estilo de color activo (Material, OLED, Perla, Ghost, Mamba Negra) |
| `scale.env` | Escala de la interfaz (`QT_SCALE_FACTOR`, elegida con el selector de escala) |
| `sound.json` | Interruptor de sonidos de evento y volumen de las notificaciones |
| `calendar.json` | Calendarios de Google conectados (direcciones iCal; permisos 600) |
| `weather.json` | Coordenadas para el clima (si faltan, se geolocaliza por IP una vez) |
| `record.json` | Opciones de grabación (resolución, fps, cursor, códec, audio) |
| `update.conf` | Ruta del clon, rama y copia activa para el actualizador |

En `~/.cache/caparazon/` viven las paletas generadas (`colors.json` y las de
cada estilo), el historial del portapapeles, la caché del calendario y del
clima, y el registro del actualizador (`update.log`).

### Posiciones y monitores

- **Barra**: arriba o abajo, por pantalla (principal y secundarias por
  separado).
- **Dock**: cuatro bordes; en laterales pasa a columna. Anclado u oculto
  (salida al acercar el puntero).
- El monitor principal lo resuelve `caparazon-wm primary-output` (prioridad de
  kscreen en Plasma, de los outputs de niri en niri).
- La barra no puede apagarse en todas las pantallas (es la entrada a los
  paneles); el dock sí. Donde la barra está apagada, sus menús siguen
  abriéndose desde el dock o los atajos.

### Escala de la interfaz

Configs → *Escala* aplica un factor (`0.5`–`1.5`) escribiendo
`~/.config/caparazon/scale.env` y recargando el servicio de systemd, que lo
lee como `EnvironmentFile`. Si el drop-in o el archivo no existen, systemd
arranca igual con escala 1: la configuración nunca puede dejar la shell sin
arrancar.

### Tema y estilos de color

- La paleta la genera el motor `accent-theme` desde el acento de KDE; la shell
  solo lee `~/.cache/caparazon/colors.json` (recarga en caliente).
- Cinco estilos conmutables en vivo en Configs → *Apariencia*.
- Estado del motor: `~/.local/bin/accent-theme doctor`.
- En niri, los temas de iconos y de cursor se cambian desde Configs
  (`caparazon-wm icon-theme --set Papirus`, `caparazon-wm cursor-theme --set …`);
  la vigilancia de `kdeglobals` propaga a niri y GTK los cambios de tema de KDE.

### Perfil energético

El chip de batería cambia el perfil con la rueda; a mano:

```bash
caparazon-wm power-profile               # estado actual (JSON)
caparazon-wm power-profile --set balanced
```

En Plasma usa Solid (powerdevil) y en niri `power-profiles-daemon`; solo cicla
por los perfiles que el motor declara disponibles en tu hardware.

### Calendario de Google

1. En [calendar.google.com](https://calendar.google.com/calendar/settings),
   entra en **Integrar calendario** y copia la **Dirección secreta en formato
   iCal** (`…/basic.ics`). Trátala como una contraseña.
2. En la shell: menú secundario → **Calendario** → botón **G**.
3. **Pegar** toma la dirección del portapapeles; ponle nombre y color y
   **Guardar**.

Cada calendario se cachea 15 minutos (`~/.cache/caparazon/calendar/`), así que
sin red el panel sigue mostrando lo último visto. Solo lectura: no crea ni
edita eventos. La credencial no sale del sistema; `gcal.py` es su único dueño.

### Música

- La carátula sale de MPRIS; para vídeos de YouTube, de la miniatura del vídeo
  (`xesam:url`).
- La rueda cambia de reproductor; el modo compacto (botón ⛶) deja la carátula
  grande con el vinilo y el espectro de `cava`.
- La elección de modo se recuerda en `~/.cache/caparazon/music-panel.json`.

## 9. Actualización y mantenimiento

La shell se actualiza sola:

- Cada hora (y 20 segundos tras arrancar) consulta GitHub; si hay commits
  nuevos, aparece un chip con punto rojo junto al reloj y el reloj se sacude
  como con una notificación.
- Al pulsarlo se abre Configs → **Actualizar ahora**, que trae los cambios,
  ejecuta `install.sh` y reinicia la shell. La actualización corre en una
  unidad transitoria de systemd (`caparazon-update`) para que el reinicio no
  la interrumpa.
- **Buscar actualizaciones** consulta al momento y deja el resultado en la
  propia fila ("Estás al día", "N commits nuevos", "sin conexión"...).
- El botón no toca nada si el clon tiene cambios locales sin commit: el aviso
  queda en gris y toca actualizar a mano. Cada intento queda en
  `~/.cache/caparazon/update.log`.

A mano, el mismo camino de siempre:

```bash
cd caparazon-shell
git pull --ff-only
./install.sh
```

Para desinstalar por completo:

```bash
./install.sh desinstalar
```

Quita la copia instalada, el servicio de systemd, los binarios de
`~/.local/bin`, el script de KWin, el atajo global y el registro del motor de
tema. La configuración previa y el dotfile de niri no se tocan.

## 10. Caparazón Shell for Niri — Alpha

> **Estado: ALPHA.** Esta implementación está en desarrollo activo: puede
> presentar limitaciones y cambiar sin previo aviso. La experiencia objetivo
> es la misma que en Plasma, adaptada al compositor
> [niri](https://github.com/YaLTeR/niri) (≥ 26.04).

Caparazón Shell for Niri **no es un proyecto aparte**: es la misma shell con
una capa de integración específica, porque niri no es KWin. Cambia el puente
con el compositor (IPC `niri msg --json` en lugar de D-Bus/KWin), los atajos
viven en el dotfile de niri y el tema de iconos lo fija la propia shell.

| | KDE Plasma | Niri (Alpha) |
| --- | --- | --- |
| Estado | Principal | Alpha |
| Detección | `caparazon-wm detect` → `kwin` | `caparazon-wm detect` → `niri` |
| Tema dinámico | Motor `accent-theme` + matugen | Paleta Material de reserva (el motor es exclusivo de Plasma); sincronía de temas KDE→niri/GTK vía `kde-theme-sync` |
| Atajos | `kglobalshortcutsrc` (`Meta`) | Bloque `binds` del dotfile |
| Escritorios y ventanas | Scripts de KWin + `org.ezku.Desktops` | IPC nativo de niri |
| Segundo clic en el dock | Minimiza | No minimiza (niri no expone minimize por IPC; el primer clic siempre enfoca) |
| Capturas | `spectacle` | Captura nativa de niri |

Las distribuciones compatibles son las mismas bases de referencia del
[apartado de compatibilidad](#5-compatibilidad); solo cambian los requisitos.

### Requisitos y dependencias específicas de niri

Parte de lo común ya está preparada con los comandos de la
[sección 7](#7-instalación) (Quickshell, módulos QML, calendario, Flathub,
fuentes…). Lo que cambia en niri es el compositor y su capa de sesión:

| Componente | Paquete / origen | Para qué |
| --- | --- | --- |
| `niri` ≥ 26.04 | Repositorio de Dux Labs (Debian/Ubuntu) o repos de tu distro | El compositor. Su paquete Debian arrastra `xwayland-satellite` (apps X11) como dependencia |
| `playerctl` | `playerctl` | Teclas multimedia (`XF86AudioPlay/Next/Prev`) del bloque `binds` |
| `power-profiles-daemon` | `power-profiles-daemon` | Perfil energético: en niri no hay powerdevil, este motor es el que responde |
| `papirus-icon-theme` | `papirus-icon-theme` | Tema de iconos por defecto en niri (nadie más lo configura) |
| `wlsunset` | `wlsunset` | Luz nocturna fuera de KWin |
| `xdg-desktop-portal-gnome` | `xdg-desktop-portal-gnome` (con `--no-install-recommends`) | Selector de archivos, impresión, capturas, permisos |
| `gnome-keyring` | `gnome-keyring` | Implementación del portal Secret que usa el portal |
| `polkit-kde-agent-1` | `polkit-kde-agent-1` | Diálogos de autenticación (`plasma-polkit-agent.service`, que arranca el dotfile) |
| `kitty` | `kitty` | Terminal del atajo `Mod+Return` del dotfile (cámbialo por la tuya) |
| `waywallen-layer-shell` | [Release de waywallen-display](https://github.com/waywallen/waywallen-display/releases) → `~/.local/bin` | Fondo de pantalla animado de Waywallen: el Flatpak no expone `zwlr_layer_shell_v1`, este cliente nativo pinta la capa `background` |

El repositorio de Dux Labs es el mismo que en la sección 7; si ya lo añadiste
para `matugen`, solo te faltan los paquetes:

```bash
# Debian Testing (Soplos y derivadas): canal OBS de Dux Labs
sudo install -dm755 /etc/apt/keyrings
curl -fsSL https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Testing/Release.key \
  | gpg --dearmor | sudo tee /etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg >/dev/null
echo 'deb [signed-by=/etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg] https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Testing/ /' \
  | sudo tee /etc/apt/sources.list.d/dux-repo.list

# Debian Sid (PikaOS y derivadas): misma receta con Debian_Unstable
#   .../home:/duxlabs-dev:/dux-repo/Debian_Unstable/Release.key
# Ubuntu 26.10 / Kubuntu 26.10: PPA
#   sudo add-apt-repository -y ppa:duxlabs/dux-repo

sudo apt update
sudo apt install -y \
  niri playerctl power-profiles-daemon papirus-icon-theme wlsunset kitty \
  polkit-kde-agent-1 gnome-keyring
sudo apt install -y --no-install-recommends xdg-desktop-portal-gnome

# Fondo de Waywallen (opcional): release manual
tar -xzf waywallen-layer-shell-<version>-<arch>.tar.gz
install -Dm755 waywallen-layer-shell-<version>-<arch>/waywallen-layer-shell ~/.local/bin/
```

El portal se instala **sin recommends** porque `xdg-desktop-portal-gnome`
arrastra `gnome-shell`, `gnome-settings-daemon` y `papers`; con
`--no-install-recommends` solo entra el backend y lo que necesita de verdad
(`nautilus` se queda: es dependencia dura del portal).

> **Plasma + niri en la misma máquina**: la configuración convive sin
> problemas, pero no instales `power-profiles-daemon` si vas a pasar la mayoría
> del tiempo en Plasma: powerdevil y este daemon pueden pelear por el governor
> de la CPU. Instálalo solo si vas a usar la sesión niri.

### Instalación en niri

El mismo `./install.sh` detecta la sesión niri y adapta todo:

- No instala el motor `accent-theme` (exclusivo de Plasma); la shell arranca
  con su paleta Material por defecto.
- No toca `kglobalshortcutsrc`: los atajos los aporta el bloque `binds` del
  dotfile.
- **Pregunta** antes de copiar el dotfile modular a
  `~/.config/niri/config.kdl` y **solo lo hace si no existe** (nunca pisa una
  config propia; si ya hay una, sugiere `diff`). Con `./install.sh -y` lo
  acepta sin preguntar.
- Ajusta el **tema de iconos** en el config de niri: respeta el que ya esté
  configurado e instalado; si el config apunta a un tema inexistente, elige el
  primero disponible entre el tema de KDE, `Papirus-Dark`, `Tela-circle-dark`,
  `Adwaita` y `breeze`.
- Valida el dotfile con `niri validate` antes de dejarlo instalado.

El arranque de la sesión lo cubre `integration/niri/config.d/50-startup.kdl`:
importa el entorno para systemd, reconstruye la caché de apps
(`kbuildsycoca6`), levanta el fondo de Waywallen si está instalado, el
maximizado de columna solitaria (`niri-solo-maximize`), el agente polkit de
KDE y el portal de GNOME.

### Tema de aplicaciones en niri

En niri no hay Plasma que repinte GTK y Qt cuando cambia el color de acento.
Eso lo resuelve el motor `accent-theme`: genera la paleta desde el wallpaper
de Waywallen y escribe los colores de GTK 3/4, de Qt y de `kdeglobals`. La
shell solo sigue lo que pone KDE.

Cuando KDE cambia el tema de iconos o el de cursor, el vigilante lee
`kdeglobals`, propaga el cambio a niri y a GTK y reinicia la shell, que carga
los iconos una sola vez al arrancar. El vigilante de wallpaper es el motor
`accent-theme`, que aplica la paleta a GTK y a Qt sin pasar por la shell:

```bash
caparazon-wm theme status      # estado del tema automático (JSON)
caparazon-wm kde-theme-sync    # lleva a niri y a GTK los temas de KDE
```

El instalador además copia las plantillas de aplicaciones de la shell
(GTK 3/4, Qt5/Qt6 vía `qt5ct`/`qt6ct` y Kvantum) a
`~/.config/caparazon/app-theme/`, y `caparazon-wm` expone el subcomando
`app-theme` para volcar la paleta a apps concretas (cava, ghostty, kitty,
konsole, Steam, Zen, Kate, Heroic). El comando `caparazon-wm app-theme` y
`caparazon-wm app-theme --set <token>` siguen disponibles para diagnósticos y
scripts; los paneles de **Niri configs** ya no lo usan.

### Atajos de teclado en niri

Vienen en `integration/niri/config.d/70-binds.kdl`:

| Atajo | Acción |
| --- | --- |
| `Mod+Space` o `Mod+D` | Menú central de aplicaciones |
| `Mod+Shift+C` | Calendario (menú secundario) |
| `Mod+Shift+A` | Panel de música |
| `Mod+Shift+M` | Monitor del sistema |
| `Mod+Shift+S` | Configs de Caparazón Shell |
| `Mod+Shift+E` | Menú de sesión |
| `Mod+Shift+P` | Apagar los monitores |
| `Mod+Q` | Cerrar la ventana activa |
| `Mod+1` … `Mod+9` | Ir al escritorio N |
| `Mod+Shift+1` … `Mod+Shift+9` | Mover la ventana al escritorio N |
| `Mod+←` `→` `↑` `↓` | Mover la ventana (misma orientación de niri invertida a propósito) |
| `Mod+Ctrl+←` `→` `↑` `↓` | Mover solo el foco |
| `Mod+Return` | Terminal (`kitty`) |
| `Mod+O` | Vista general de niri |
| `Mod+Shift+/` | Overlay de atajos |

Los menús también se abren desde la terminal o scripts con
`caparazon-shell-ipc`:

```bash
caparazon-shell-ipc menu2 open configs     # Configs de Caparazón Shell
caparazon-shell-ipc menu toggle            # menú central
caparazon-shell-ipc power toggle           # menú de sesión
```

## 11. Para desarrolladores

### Estructura del repositorio

```text
caparazon-shell/
├── shell.qml              # punto de entrada: servicios globales y estado
├── modules/
│   ├── bar/               # barra, bandeja, pagers, medidores, menú de sesión
│   ├── dock/              # dock, apps ancladas, widget de música
│   ├── appmenu/           # menú central, emojis, portapapeles, anclajes
│   ├── secondmenu/        # paneles: calendario, música, sistema, configs…
│   ├── music/             # espectro, carátulas, vinilo
│   ├── icons/             # resolución de iconos y vigilancia de temas
│   └── profile/           # avatar y nombre del usuario
├── theme/                 # tokens Material 3, paletas y estilos
├── components/            # piezas visuales compartidas
├── scripts/               # lanzador de la shell, reparación, sonidos, lyrics
├── integration/
│   ├── bin/               # caparazon-wm, guardián, actualizador, IPC
│   ├── kwin/              # scripts de KWin (ventanas y escritorios)
│   ├── niri/              # dotfile modular de niri (config.d/)
│   ├── systemd/           # unit de usuario caparazon-shell.service
│   ├── theme/             # plantillas y descriptores de accent-theme
│   └── autostart/         # puentes de arranque de sesión
├── assets/fonts/          # tipografía de firma
├── tests/                 # suite pytest (contratos QML, CLI y dotfiles)
└── install.sh
```

`shell.qml` crea **una sola instancia** de cada servicio (ventana activa,
escritorios, recursos, portapapeles, notificaciones) y reparte el estado a las
barras y docks de cada monitor: no se duplica ningún proceso por pantalla.

### Integración con el compositor

La shell nunca habla con el compositor de forma directa: todo pasa por
`caparazon-wm` (`integration/bin/caparazon-wm.py` → `~/.local/bin/caparazon-wm`),
que detecta la sesión y despacha a un backend KWin o niri:

```bash
caparazon-wm detect            # kwin | niri
caparazon-wm workspaces        # escritorios (mismo JSON en ambos)
caparazon-wm windows           # ventana activa: appId, título, appIds
caparazon-wm primary-output    # monitor principal
caparazon-wm window-action …   # clic del dock: enfocar / minimizar / restaurar
caparazon-wm monitors          # estado de salidas; --apply persiste cambios
caparazon-wm power-profile     # perfil energético
caparazon-wm brightness        # brillo DDC/CI de monitores externos
caparazon-wm nightlight        # luz nocturna
caparazon-wm screenshot        # captura (niri nativo / spectacle)
caparazon-wm record            # grabación con GPU Screen Recorder (Flatpak)
caparazon-wm icon-theme        # temas de iconos (niri) y sincronía con KDE
caparazon-wm keyboard-layout   # idioma de teclado (niri)
caparazon-wm logout            # cerrar sesión según el compositor
```

Los watchers (`watch-workspaces`, `watch-windows`) emiten una línea JSON por
evento; el QML solo parsea esa salida. En KWin, los datos de escritorios viajan
por el journal del compositor leído con `journalctl -f` (evita un proceso por
monitor); en niri, por el `event-stream` del IPC.

### Bucle de desarrollo

Quickshell recarga al guardar:

```bash
quickshell -p ~/Projects/caparazon-shell
journalctl --user -f _COMM=quickshell
```

Este repositorio es la fuente de verdad: se edita aquí y se commitea. Para
trabajar sobre el clon, deja el arranque automático apuntando a esa ruta (el
instalador respeta una copia existente y no crea una segunda).

Tests con pytest (venv en `.venv`, utilidades con `uv`):

```bash
uv run pytest -q                     # suite completa
.venv/bin/pytest tests/test_menus_animacion.py -q   # un archivo
uv run ruff check                    # lint de Python
niri validate -c integration/niri/config.kdl        # dotfile de niri
```

## Créditos

- Ideas adaptadas de
  [caelestia-dots/shell](https://github.com/caelestia-dots/shell) y
  [ladybug-me/caelestia-kde](https://github.com/ladybug-me/caelestia-kde).
- Dock y gestión de ventanas inspirados en
  [ekremx25/quickshell](https://github.com/ekremx25/quickshell) (MIT).
- `niri`, `quickshell` y `matugen` se distribuyen para Debian y Ubuntu mediante
  el [repositorio de Dux Labs](https://github.com/duxlabs-dev/dux-repo).

## 12. Licencia

GPL-3.0. Ver [LICENSE](LICENSE).

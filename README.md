# Caparazón Shell

**Español** | [English](README.en.md)

![Licencia GPL-3.0](https://img.shields.io/badge/licencia-GPL--3.0-blue)
![KDE Plasma 6 · Wayland](https://img.shields.io/badge/KDE_Plasma-6_%C2%B7_Wayland-1d99f3)
![Quickshell 0.3+](https://img.shields.io/badge/Quickshell-0.3%2B-41cd52)
![Niri: Alpha](https://img.shields.io/badge/Niri-Alpha-orange)

**Una shell de escritorio moderna basada en QuickShell para KDE Plasma, diseñada
para ofrecer una experiencia visual unificada, dinámica y lista para utilizar,
sin reemplazar el escritorio Plasma.**

![Escritorio de Caparazón Shell en KDE Plasma: barra flotante y dock](docs/screenshots/01-escritorio.png)

---

## Instalación fácil

Copia y pega esto en tu terminal y listo: con eso ya vas a tener
Caparazón Shell.

```bash
curl -fsSL https://raw.githubusercontent.com/ezku100/caparazon-shell/main/get.sh | bash
```

Funciona en **Debian, Ubuntu, Arch y Fedora** (y sus derivadas, como
Soplos, PikaOS, Kubuntu, CachyOS o Garuda) con KDE Plasma 6 en Wayland.
El instalador detecta tu distro, resuelve las dependencias solo y deja
la shell arrancando con tu sesión. Si ya la tenías instalada, actualiza
tu copia y el actualizador integrado sigue funcionando igual.

¿Prefieres instalar a mano o ver qué hace cada paso? Está todo en la
sección [7. Instalación](#7-instalación).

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
[Quickshell](https://github.com/quickshell-mirror/quickshell) para KDE Plasma:
barra flotante, dock con agrupación de ventanas, menú central de aplicaciones,
menú secundario con paneles (calendario, música, monitor del sistema, ajustes
rápidos y configuración), notificaciones, tema dinámico Material 3 y
herramientas de sistema en un solo proyecto.

**No sustituye KDE Plasma**: KWin y los servicios de Plasma (energía, pantallas,
atajos globales, acento de color) siguen siendo el motor. Caparazón aporta la
interfaz, las animaciones y una experiencia coherente encima.

El objetivo: instalar, reiniciar la sesión y tener un escritorio moderno sin
configurar widget a widget.

## 2. Filosofía y objetivos

- **Complementaria, no sustituta.** Se apoya en Plasma; todo el contacto con
  el compositor pasa por `caparazon-wm`.
- **Experiencia unificada.** Barra, dock, menús, avisos y paneles comparten
  tokens de diseño, animaciones y comportamiento.
- **Dinámica por defecto.** La paleta Material 3 sale del acento de KDE y se
  recarga en caliente.
- **Lista para usar.** El instalador deja la shell arrancando con la sesión,
  registra el atajo global e instala el tema dinámico.
- **Honestidad técnica.** Cada dependencia está documentada, incluidas las
  opcionales de cada función.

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
- **Diseño**: visualizador de fondo del escritorio (barras, ondas o barras
  sólidas), con opción para mostrarlo o no en los monitores secundarios.
- **Monitor del sistema**: gráficas históricas de CPU/RAM/GPU/swap/red,
  temperatura y modelo de CPU.
- **Configs de Caparazón Shell**: escala de la interfaz, estilos de color,
  posiciones de barra y dock, visualizador compacto (vinilo o cassette),
  actualizaciones y más.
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
  (claro), **Ghost**, **Mamba Negra** y **Liquid Glass**; se cambian en vivo desde Configs.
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
- **Panel de energía**: un clic en la batería o en el perfil abre la carga, el
  tiempo restante, la salud, el perfil, «mantener despierto» y, en Plasma, el
  bloqueo automático de pantalla y sus minutos.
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

Capturas en KDE Plasma con el estilo Material activo:

### Escritorio

![Escritorio completo en KDE Plasma](docs/screenshots/01-escritorio.png)

### Menú central de aplicaciones

![Menú central abierto con el buscador y categorías](docs/screenshots/02-menu-central.png)

### Smart Dock

![Dock con menú contextual de una app agrupada](docs/screenshots/03-dock-contextual.png)

### Ajustes rápidos

![Panel de ajustes rápidos](docs/screenshots/04-ajustes-rapidos.png)

### Calendario

![Panel de calendario](docs/screenshots/05-calendario.png)

### Música

Modo compacto:

![Panel de música en modo compacto](docs/screenshots/06-musica-compacto.png)

Modo normal:

![Panel de música en modo normal](docs/screenshots/06-musica-normal.png)

### Monitor del sistema

![Monitor del sistema con las gráficas históricas](docs/screenshots/07-monitor-sistema.png)

### Configs de Caparazón Shell

![Panel Configs de Caparazón Shell](docs/screenshots/08-configs.png)

<!--
  CAPTURAS PENDIENTES — subir a docs/screenshots/ y descomentar:

  09-menu-sesion.png   Menú de sesión con la despedida en japonés.
  10-niri.png          Escritorio completo en la sesión niri (Alpha).

![Menú de sesión](docs/screenshots/09-menu-sesion.png)
![Sesión niri](docs/screenshots/10-niri.png)
-->

## 5. Compatibilidad

Caparazón Shell tiene **dos implementaciones** dentro del mismo proyecto:

| Implementación | Compositor | Estado |
| --- | --- | --- |
| Caparazón Shell para KDE Plasma | KWin (Plasma 6, Wayland) | **Principal** |
| Caparazón Shell for Niri | niri ≥ 26.04 | **Alpha** (en desarrollo) |

Distribuciones de referencia:

| Distribución | Base | KDE Plasma | Niri |
| --- | --- | --- | --- |
| [Soplos Linux](https://soploslinux.com/) (Tyson) | Debian Testing | Probada | Probada |
| Otras Debian Testing con Plasma 6 | Debian Testing | Potencialmente compatible | Potencialmente compatible |
| [PikaOS](https://www.pikaos.com/) 4 | Debian Sid | Probada | Probada |
| Otras Debian Sid con Plasma 6 | Debian Sid | Potencialmente compatible | Potencialmente compatible |
| [Kubuntu 26.10](https://kubuntu.org/) | Ubuntu 26.10 | Probada | Probada |
| [Kubuntu 26.04 LTS](https://kubuntu.org/) | Ubuntu 26.04 LTS | Probada | Probada |
| Otras Ubuntu 26.10 con Plasma 6 | Ubuntu 26.10 | Potencialmente compatible | Potencialmente compatible |
| [CachyOS](https://cachyos.org/) (edición KDE) | Arch | En pruebas | Potencialmente compatible |
| [Fedora](https://fedoraproject.org/) 45 (edición KDE Plasma) | Fedora | Probada | Potencialmente compatible |
| Linux Mint 27 | Ubuntu 26.04 LTS | **Experimental** | No |

- **Probada**: la shell se instala y ejecuta en esa base tal como documenta
  este README.
- **En pruebas**: ya se instala con la documentación de las demás (sección
  [7.5](#75-preparar-la-base-cachyos-arch-y-derivadas)) y hay usuarios que
  la usan y reportan (de CachyOS llegan los bugs de apps X11 ya corregidos),
  pero la base todavía se está testeando de primera mano.
- **Experimental** (Mint 27): el instalador fuerza el repositorio Dux Labs
  al canal de Ubuntu 26.04 y pide confirmación explícita. Mint trae
  Cinnamon de fábrica y la shell es para KDE Plasma 6: **tienes que tener
  KDE Plasma 6 instalado y entrar en sesión Plasma**; en Cinnamon no va a
  funcionar. Puede romperse en actualizaciones y no hay soporte
  garantizado. Mint anterior a 27 no está soportado.
- **Potencialmente compatible**: cumple los requisitos (Qt 6, Quickshell 0.3+,
  Plasma 6 o niri 26.04) pero no se ha verificado de primera mano.

Requiere Plasma 6 sobre Wayland (usa KWin, KGlobalAccel, Solid y kscreen). No
soporta Plasma 5 ni X11.

## 6. Requisitos y dependencias

Dependencias verificadas en el código, con el paquete APT que las aporta y su
uso dentro del proyecto.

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

`wtype` no tiene paquete en Debian/Ubuntu; se compila desde
[wtype en GitHub](https://github.com/atx/wtype). Sin él, el emoji se copia al
portapapeles.

## 7. Instalación

Este apartado documenta la instalación de la **implementación principal:
KDE Plasma**. La implementación para niri es independiente y tiene requisitos
propios: ver [Caparazón Shell for Niri — Alpha](#10-caparazón-shell-for-niri--alpha).

### Instalación fácil (recomendada)

La forma recomendada es el comando único del
[inicio de este README](#instalación-fácil). El script
([`get.sh`](get.sh), legible en el repo) detecta tu distro, instala solo
las dependencias que faltan —incluido el repositorio que aporta
Quickshell 0.3+ y matugen en cada base—, clona el proyecto en
`~/Proyectos/caparazon-shell` y corre el mismo `./install.sh` de la
instalación manual. El resultado es exactamente el mismo: si ya tenías
la shell instalada, actualiza tu clon existente y el actualizador
integrado sigue funcionando igual. Nada que borrar ni reconfigurar.

Si prefieres hacerlo a mano, sigue con las secciones siguientes.

### 7.1 Repositorios de paquetes necesarios

**Quickshell** y **matugen** se obtienen del repositorio de **Dux Labs**
(comunidad de DMS):

- **Debian Testing / Sid**: canal OBS `home:duxlabs-dev:dux-repo`
  (`matugen`; en Debian Testing `quickshell` ya está en los repos oficiales).
  En PikaOS están en sus propios repositorios.
- **Ubuntu 26.10 / Kubuntu 26.10**: PPA `ppa:duxlabs/dux-repo`.
- **CachyOS / Arch**: no hace falta ninguno — `quickshell` y `matugen`
  están en los repositorios oficiales (extra).
- **Fedora**: COPR `avengemedia/danklinux` — el `quickshell` oficial de
  Fedora (0.2.x) no carga la shell; el COPR aporta Quickshell 0.3+ y
  matugen.

La grabación de pantalla usa **GPU Screen Recorder** desde Flathub
(`com.dec05eba.gpu_screen_recorder`).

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

Notas:

- `plasma-workspace`, `kde-spectacle` y el portal de Plasma ya vienen con el
  escritorio. `network-manager`, `bluez`, `pipewire` y `wireplumber` también,
  pero se listan para instalaciones mínimas.
- No instales `power-profiles-daemon` en Plasma: el perfil lo lleva powerdevil
  y los dos motores pueden pelear por el governor de la CPU. Solo hace falta
  en [niri](#10-caparazón-shell-for-niri--alpha).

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

### 7.4 Preparar la base: Ubuntu 26.04 LTS / 26.10 (Kubuntu 26.04 LTS, 26.10 y derivadas)

Probada sobre Kubuntu 26.04 LTS y 26.10 con KDE Plasma y con la sesión niri de la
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

Notas:

- La grabadora va **vía Flatpak** (`flatpak run
  com.dec05eba.gpu_screen_recorder`); el paquete `gpu-screen-recorder` de
  `universe` no lo usa la shell.
- `kde-spectacle` viene con Kubuntu; añádelo si tu instalación es mínima.

### 7.5 Preparar la base: CachyOS (Arch y derivadas)

**En pruebas**: CachyOS trae Quickshell y Matugen en sus repositorios
oficiales (extra), así que la instalación es tan directa como en las bases
APT. De aquí llegan los reportes de usuarios (el arreglo de XAUTHORITY para
las apps X11 nació de ellos), pero la base todavía no se verifica de
primera mano.

No hace falta el repositorio de Dux Labs: `quickshell` y `matugen` están en
extra.

```bash
# 1) Flathub (grabación de pantalla)
sudo pacman -S --needed flatpak
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

# 2) Todo lo que necesita Caparazón Shell en CachyOS
sudo pacman -S --needed \
  quickshell qt6-declarative \
  dbus glib2 wl-clipboard \
  python python-dateutil python-gobject \
  matugen inotify-tools util-linux git curl \
  xdg-utils xdg-user-dirs procps-ng \
  ddcutil cava mpv \
  networkmanager bluez pipewire pipewire-pulse wireplumber \
  noto-fonts noto-fonts-cjk

# 3) Grabadora de pantalla (Flatpak)
flatpak install -y flathub com.dec05eba.gpu_screen_recorder
```

Notas:

- La edición KDE de CachyOS ya trae Plasma: `qdbus6`, `kscreen-doctor`,
  `kreadconfig6`/`kwriteconfig6`, `kbuildsycoca6`, `spectacle` y el portal
  KDE vienen con el escritorio.
- En una instalación mínima sin Plasma añade las herramientas de KDE y el
  portal: `sudo pacman -S --needed kconfig kservice kscreen libkscreen
  qt6-tools dbus glib2 spectacle xdg-desktop-portal-kde` (`kconfig` aporta
  `kreadconfig6`/`kwriteconfig6`, `kservice` aporta `kbuildsycoca6`,
  `kscreen`/`libkscreen` aportan `kscreen-doctor` y `qt6-tools` aporta
  `qdbus6`).
- No instales `power-profiles-daemon` en Plasma: el perfil lo lleva
  powerdevil, igual que en las demás distros. Solo hace falta en niri (ver
  la [sección 10](#10-caparazón-shell-for-niri--alpha)).
- Para la sesión niri añade `playerctl`, `wlsunset` y
  `power-profiles-daemon`.

### 7.6 Preparar la base: Fedora 45 (edición KDE Plasma)

Probada en Fedora 45 KDE (Plasma 6.8, Qt 6.12). El Quickshell oficial
de Fedora es 0.2.x y no carga la shell: hace falta el COPR
`avengemedia/danklinux`, que también aporta matugen.

```bash
# 1) COPR con Quickshell 0.3+ y matugen
sudo dnf -y copr enable avengemedia/danklinux

# 2) Todo lo que necesita Caparazón Shell en Fedora
sudo dnf -y install \
  quickshell matugen \
  qt6-qtdeclarative kf6-kconfig kf6-kservice libkscreen \
  wl-clipboard python3 python3-dateutil python3-gobject \
  inotify-tools util-linux git curl xdg-utils xdg-user-dirs procps-ng \
  ddcutil cava mpv flatpak \
  NetworkManager bluez pipewire wireplumber \
  google-noto-sans-fonts google-noto-sans-cjk-fonts \
  dbus-tools glib2

# 3) Fedora no trae qdbus6: enlace local a qdbus-qt6
mkdir -p ~/.local/bin
ln -sf "$(command -v qdbus-qt6)" ~/.local/bin/qdbus6

# 4) Grabadora de pantalla (Flatpak)
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user -y flathub com.dec05eba.gpu_screen_recorder
```

### 7.7 Instalar Caparazón Shell

Con los requisitos listos, la instalación es un solo comando:

```bash
git clone https://github.com/ezku100/caparazon-shell.git
cd caparazon-shell
./install.sh
```

**Qué hace el instalador**:

1. Comprueba `quickshell`, `ddcutil` (brillo DDC/CI de monitores externos)
   y `python3-dateutil`; si faltan, indica el paquete exacto para tu gestor
   (`apt` o `pacman`).
2. Copia la shell a `~/.config/quickshell/caparazon` (reutiliza la copia
   existente si el arranque ya apunta a ella).
3. Instala el servicio de usuario `caparazon-shell.service`, que arranca con
   la sesión y reinicia la shell si cae. El lanzador
   (`scripts/caparazon-shell`) aplica la escala y el entorno de sesión.
4. Instala en `~/.local/bin` (`caparazon-wm`, `caparazon-shell-ipc`,
   `caparazon-shell-path`, guardián, actualizador, demonio `ezku-desktops`) y
   el script de KWin `ezkudesktops`.
5. Registra el atajo global **Meta** en `kglobalshortcutsrc` (mueve el
   lanzador de Plasma a `Alt+F1`). En niri los atajos van en el bloque `binds`.
6. Clona el motor [`accent-theme`](https://github.com/ezku100/accent-theme),
   registra las plantillas de los seis estilos, genera las paletas y valida
   que no falte ningún token. En niri se salta y la shell usa su paleta de
   reserva.
7. Pregunta antes de copiar el dotfile de niri (solo si
   `~/.config/niri/config.kdl` no existe). En Plasma responde `n`.
8. Instala el actualizador automático (`~/.config/caparazon/update.conf`).

Opciones:

```bash
./install.sh                # instala (pregunta antes de copiar el dotfile de niri)
./install.sh -y             # instala sin preguntar (acepta el dotfile de niri)
CAPARAZON_ASSUME_YES=1 ./install.sh   # equivalente, no interactivo
./install.sh desinstalar    # quita todo lo que instaló
./install.sh help           # ayuda
```

Variables: `CAPARAZON_COMPOSITOR=kde|niri` fuerza la detección de sesión;
`ACCENT_THEME_REPO` y `ACCENT_THEME_SOURCE` apuntan a otro motor de tema.

Para probarla al momento:

```bash
quickshell -p ~/.config/quickshell/caparazon
```

En el siguiente inicio de sesión arranca sola. Si instalaste con Plasma ya
abierto, reinicia KWin (o la sesión) para que recoja el atajo global.

### 7.7 Atajo global manual en KDE

El instalador crea `~/.local/share/applications/net.local.quickshell-2.desktop`
y escribe el atajo en `~/.config/kglobalshortcutsrc`, pero KWin lo aplica al
reiniciar la sesión. Si la tecla **Meta** sigue abriendo el lanzador de Plasma
o no abre el menú:

1. Abre **Configuración del sistema → Teclado → Atajos de teclado**, busca
   **Caparazon Menu** (sección **Servicios del sistema**) y asígnale **Meta**.
2. Cambia **Activar lanzador de aplicaciones** (Plasma) de **Meta** a
   **Alt+F1** o quítale el atajo: KGlobalAccel no dispara dos acciones con la
   misma tecla.
3. Si prefieres editarlo a mano, deja en `~/.config/kglobalshortcutsrc`:

   ```ini
   [services][net.local.quickshell-2.desktop]
   _launch=Meta
   ```

   después ejecuta `kbuildsycoca6 --noincremental` y reinicia la sesión (o
   KWin).

El comando que lanza el atajo (útil para probarlo o crear el `.desktop` si
falta, con `X-KDE-GlobalAccel-CommandShortcut=true`):

```bash
quickshell -p ~/.config/quickshell/caparazon ipc call menu toggle
```

### 7.8 Solución de problemas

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
| `style.json` | Estilo de color activo (Material, OLED, Perla, Ghost, Mamba Negra, Liquid Glass) |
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

Configs → *Escala* aplica un factor (`0.5`–`1.5`) en
`~/.config/caparazon/scale.env` y recarga el servicio de systemd, que lo lee
como `EnvironmentFile`. Si el archivo falta, arranca con escala 1.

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

El bloqueo automático de Plasma también tiene su orden:

```bash
caparazon-wm screen-lock                 # estado actual (JSON)
caparazon-wm screen-lock --set off
caparazon-wm screen-lock --timeout 15    # minutos
```

### Calendario de Google

1. En [calendar.google.com](https://calendar.google.com/calendar/settings),
   entra en **Integrar calendario** y copia la **Dirección secreta en formato
   iCal** (`…/basic.ics`). Trátala como una contraseña.
2. En la shell: menú secundario → **Calendario** → botón **G**.
3. **Pegar** toma la dirección del portapapeles; ponle nombre y color y
   **Guardar**.

Caché de 15 minutos en `~/.cache/caparazon/calendar/`; sin red muestra lo
último visto. Solo lectura: no crea ni edita eventos.

### Música

- La carátula sale de MPRIS; para vídeos de YouTube, de la miniatura del vídeo
  (`xesam:url`).
- La rueda cambia de reproductor; el modo compacto (botón ⛶) deja la carátula
  grande con el vinilo y el espectro de `cava`.
- En **Diseño** se elige el visualizador de fondo (o se quita): **barras**,
  **ondas** o **sólidas** nacen del borde inferior y ocupan un cuarto del
  alto de cada monitor (principal y secundarios) a todo el ancho, sobre el
  wallpaper y detrás de barra, dock y ventanas. Un interruptor permite
  limitarlo al monitor principal. El visualizador compacto (vinilo o
  cassette) se elige en **Configs de Caparazón Shell → Música**. Las sólidas
  son barras finas, juntas y
  opacas con el degradado del modo compacto; cada una usa su propia banda del
  espectro y se mueve por separado, crecen sólo hacia arriba y su base no
  muestra redondeo al nacer del borde. En pausa o silencio desaparecen por
  completo. Sólo pinta y gasta `cava` mientras hay música sonando.
- La elección de modo y del visualizador se recuerda en
  `~/.cache/caparazon/music-panel.json`.

## 9. Actualización y mantenimiento

La shell se actualiza sola:

- Cada hora (y a los 20 s de arrancar) consulta GitHub. Si hay commits nuevos,
  aparece un chip con punto rojo junto al reloj.
- Al pulsarlo se abre Configs → **Actualizar ahora**, que trae los cambios,
  ejecuta `install.sh` y reinicia la shell en una unidad transitoria
  (`caparazon-update`).
- **Buscar actualizaciones** consulta al momento y muestra el resultado en la
  fila.
- Si el clon tiene cambios locales sin commit, el botón queda en gris. Cada
  intento se registra en `~/.cache/caparazon/update.log`.

A mano:

```bash
cd caparazon-shell
git pull --ff-only
./install.sh
```

Para desinstalar:

```bash
./install.sh desinstalar
```

Quita la copia instalada, el servicio de systemd, los binarios de
`~/.local/bin`, el script de KWin, el atajo global y el registro del motor de
tema. No toca tu configuración ni el dotfile de niri.

## 10. Caparazón Shell for Niri — Alpha

> **Estado: ALPHA.** En desarrollo activo; puede cambiar sin aviso. Es la
> misma shell adaptada al compositor [niri](https://github.com/YaLTeR/niri)
> (≥ 26.04).

Caparazón Shell for Niri usa IPC `niri msg --json` en lugar de D-Bus/KWin, los
atajos viven en el dotfile de niri y el tema de iconos lo fija la shell.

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
| `niri` ≥ 26.04 | Repositorio de Dux Labs (Debian/Ubuntu) o repos de tu distro | Compositor. Arrastra `xwayland-satellite` para apps X11 |
| `playerctl` | `playerctl` | Teclas multimedia del bloque `binds` |
| `power-profiles-daemon` | `power-profiles-daemon` | Perfil energético (en niri no hay powerdevil) |
| `papirus-icon-theme` | `papirus-icon-theme` | Tema de iconos por defecto en niri |
| `wlsunset` | `wlsunset` | Luz nocturna fuera de KWin |
| `xdg-desktop-portal-gnome` | `xdg-desktop-portal-gnome` (con `--no-install-recommends`) | Selector de archivos, capturas y permisos |
| `gnome-keyring` | `gnome-keyring` | Portal Secret |
| `polkit-kde-agent-1` | `polkit-kde-agent-1` | Diálogos de autenticación (`plasma-polkit-agent.service`) |
| `kitty` | `kitty` | Terminal de `Mod+Return` (cámbialo por la tuya) |
| `waywallen-layer-shell` | [Release de waywallen-display](https://github.com/waywallen/waywallen-display/releases) → `~/.local/bin` | Fondo animado de Waywallen (release manual) |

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

`--no-install-recommends` evita arrastrar `gnome-shell`, `gnome-settings-daemon`
y `papers`.

Si convives con Plasma, instala `power-profiles-daemon` solo si vas a usar
niri a diario: powerdevil y este daemon pueden pelear por el governor de la
CPU.

### Instalación en niri

El mismo `./install.sh` detecta la sesión niri y adapta todo:

- No instala `accent-theme` (exclusivo de Plasma); usa la paleta Material por
  defecto.
- No toca `kglobalshortcutsrc`: los atajos van en el bloque `binds` del
  dotfile.
- Pregunta antes de copiar el dotfile a `~/.config/niri/config.kdl` y solo si
  no existe (`./install.sh -y` lo acepta sin preguntar; si ya hay uno, sugiere
  `diff`).
- Ajusta el tema de iconos en el config de niri si el que apunta no existe
  (elige entre el de KDE, `Papirus-Dark`, `Tela-circle-dark`, `Adwaita` y
  `breeze`).
- Valida el dotfile con `niri validate`.

El arranque de la sesión lo cubre `integration/niri/config.d/50-startup.kdl`:
importa el entorno para systemd, reconstruye la caché de apps
(`kbuildsycoca6`), levanta el fondo de Waywallen si está instalado, el
maximizado de columna solitaria (`niri-solo-maximize`), el agente polkit de
KDE y el portal de GNOME.

### Tema de aplicaciones en niri

En niri no hay Plasma que repinte GTK y Qt. El motor `accent-theme` genera la
paleta desde el wallpaper de Waywallen y escribe los colores de GTK 3/4, Qt y
`kdeglobals`. El vigilante de wallpaper es el motor `accent-theme`, que aplica
la paleta sin pasar por la shell; los cambios de tema de iconos o cursor en
KDE se leen de `kdeglobals` y se propagan a niri y GTK.

```bash
caparazon-wm theme status      # estado del tema automático (JSON)
caparazon-wm kde-theme-sync    # lleva a niri y a GTK los temas de KDE
```

El instalador copia las plantillas de aplicaciones (GTK 3/4, Qt5/Qt6 vía
`qt5ct`/`qt6ct` y Kvantum) a `~/.config/caparazon/app-theme/`. Los comandos
`caparazon-wm app-theme` y `caparazon-wm app-theme --set <token>` vuelcan la
paleta a apps concretas (cava, ghostty, kitty, konsole, Steam, Zen, Kate,
Heroic) para diagnósticos y scripts; los paneles de **Niri configs** ya no
los usan.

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
caparazon-shell-ipc menu2 open energia     # energía y batería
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

`shell.qml` crea una sola instancia de cada servicio y reparte el estado a las
barras y docks de cada monitor.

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
caparazon-wm brightness        # brillo del portátil o del monitor externo (DDC/CI)
caparazon-wm nightlight        # luz nocturna
caparazon-wm screenshot        # captura (niri nativo / spectacle)
caparazon-wm record            # grabación con GPU Screen Recorder (Flatpak)
caparazon-wm icon-theme        # temas de iconos (niri) y sincronía con KDE
caparazon-wm keyboard-layout   # idioma de teclado (niri)
caparazon-wm logout            # cerrar sesión según el compositor
```

Los watchers (`watch-workspaces`, `watch-windows`) emiten una línea JSON por
evento. En KWin los datos viajan por el journal del compositor
(`journalctl -f`); en niri, por el `event-stream` del IPC.

### Bucle de desarrollo

Quickshell recarga al guardar:

```bash
quickshell -p ~/Projects/caparazon-shell
journalctl --user -f _COMM=quickshell
```

El repositorio es la fuente de verdad: edita y commitea aquí. El instalador
respeta una copia existente y no crea una segunda.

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

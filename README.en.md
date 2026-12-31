# Caparazón Shell

[Español](README.md) | **English**

![License GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-blue)
![KDE Plasma 6 · Wayland](https://img.shields.io/badge/KDE_Plasma-6_%C2%B7_Wayland-1d99f3)
![Quickshell 0.3+](https://img.shields.io/badge/Quickshell-0.3%2B-41cd52)
![Niri: Alpha](https://img.shields.io/badge/Niri-Alpha-orange)

**A modern desktop shell built with QuickShell for KDE Plasma, designed to
deliver a unified, dynamic, ready-to-use visual experience without replacing
the Plasma desktop.**

![Caparazón Shell desktop on KDE Plasma: floating bar and dock](docs/screenshots/01-escritorio.png)

---

## Table of contents

1. [What is Caparazón Shell?](#1-what-is-caparazón-shell)
2. [Philosophy and goals](#2-philosophy-and-goals)
3. [Features](#3-features)
4. [Screenshot gallery](#4-screenshot-gallery)
5. [Compatibility](#5-compatibility)
6. [Requirements and dependencies](#6-requirements-and-dependencies)
7. [Installation](#7-installation)
8. [Customization and configuration](#8-customization-and-configuration)
9. [Updates and maintenance](#9-updates-and-maintenance)
10. [Caparazón Shell for Niri — Alpha](#10-caparazón-shell-for-niri--alpha)
11. [For developers](#11-for-developers)
12. [License](#12-license)

---

## 1. What is Caparazón Shell?

Caparazón Shell is an interface layer written in QML with
[Quickshell](https://github.com/quickshell-mirror/quickshell) for KDE Plasma:
floating bar, window-grouping dock, central application menu, secondary menu
with panels (calendar, music, system monitor, quick settings and
configuration), notifications, dynamic Material 3 theming and system tools in
a single project.

**It does not replace KDE Plasma**: KWin and the Plasma services (power, displays,
global shortcuts, accent color) remain the engine. Caparazón provides the
interface, animations and a coherent experience on top.

The goal: install, restart the session and get a modern desktop without
configuring widget by widget.

## 2. Philosophy and goals

- **Complementary, not a replacement.** It builds on Plasma; all contact with
  the compositor goes through `caparazon-wm`.
- **Unified experience.** Bar, dock, menus, notifications and panels share
  design tokens, animations and behavior.
- **Dynamic by default.** The Material 3 palette comes from KDE's accent color
  and reloads live.
- **Ready to use.** The installer leaves the shell starting with the session,
  registers the global shortcut and installs the dynamic theme.
- **Technical honesty.** Every dependency is documented, including optional
  ones for each feature.

## 3. Features

### Floating bar

- Rises from the top (or bottom) edge with concave curves, soft shadow and
  88 % of the monitor width; adapts by itself to narrow screens.
- Clock with calendar, ephemeral notification and song-change notices,
  collapsible system tray (with remembered state), virtual desktop pager in
  kanji numerals, focused app icon and name, CPU/RAM/GPU/swap/network rings
  with tooltips, power profile selector, network and Bluetooth status, and
  volume control.
- Configurable position: top or bottom, per monitor.

### Smart Dock

- Pinned apps and open windows grouped by application, with instance counter
  and right-click context menu: open new window, pin/unpin and the `.desktop`
  actions.
- One click focuses the window; the next minimizes it; if it was minimized it
  restores it.
- Hidden by default: appears when the pointer approaches the edge where it
  lives and hides when leaving. It can be switched to **pinned** (always
  visible, reserving a strip) from Configs.
- Lives on any of the four edges; on the sides it becomes a column with the
  compact music card.

### Central application menu

- Search with categories, usage history, emojis and file search.
- Navigable with arrow keys and `Enter`; `Esc` closes or clears.
- Right-click on an app: floating menu with actions, **pin to dock** and
  **hide app** (`Ctrl+H` brings it back).
- Built-in clipboard history.
- Global shortcut: the **Meta** key opens and closes it.

### Secondary menu and quick settings

A second panel with tabs (click on the clock or shortcut) that includes:

- **Calendar**: Google Calendar events in read-only mode via secret iCal
  address (no OAuth), with recurrences, offline cache and notification
  history.
- **Music**: cover art, title, artist and controls for the active MPRIS player;
  player switching with the wheel; compact mode with vinyl and live audio
  spectrum; background visualizer (bars, waves or solid bars) in the bottom
  quarter of the primary monitor.
- **System monitor**: historical CPU/RAM/GPU/swap/network graphs, temperature
  and CPU model.
- **Caparazón Shell Configs**: interface scale, color styles, bar and dock
  positions, music options, updates and more.
- **Quick settings**: Wi-Fi, Bluetooth, audio devices, external monitor
  brightness, night light, screenshots, screen recording, power profile,
  profile card with weather and quote of the day, "do not disturb" and "keep
  awake".

### Dynamic Material 3 theme

- The palette comes from KDE's accent color through
  [matugen](https://github.com/WillPower3309/matugen) and the
  [`accent-theme`](https://github.com/ezku100/accent-theme) engine, and reloads
  live.
- Five ready-to-use color styles: **Material**, **OLED**, **Perla** (light),
  **Ghost**, **Mamba Negra** and **Liquid Glass**; switch them live from Configs.
- Coherent icon tinting based on each style's surface.

### Notifications and sound

- The shell is the notification server (`org.freedesktop.Notifications`):
  notifications appear as a chip next to the clock and fade away on their own.
- Persistent notification history in the calendar panel.
- Event sounds using the standard KDE sound themes (XDG sound theme), with
  their own switch and volume for notifications.

### System integration

- **Power**: power profile (power saver/balanced/performance) with the wheel
  over the battery chip; uses KDE Solid on Plasma and power-profiles-daemon on
  niri.
- **Energy panel**: clicking the battery or the profile opens charge, time left,
  health, profile, "keep awake" and, on Plasma, automatic screen locking and
  its delay.
- **Displays**: primary monitor, monitor settings (niri), external monitor
  brightness via DDC/CI and night light.
- **Windows**: focus, minimize, restore, move between workspaces and window
  styles according to the compositor.
- **Virtual desktops**: per-screen pager with active halo and occupied marker.
- **Multi-monitor**: bar and dock per screen, with independent toggles for
  primary and secondary screens.
- **Session**: lock, log out, restart and shut down from the session menu,
  with a letter-by-letter Japanese farewell before executing.

### Included tools

- `caparazon-wm`: single CLI for contacting the compositor (KWin or niri),
  which also exposes subcommands for diagnostics and scripts.
- Built-in updater with visual notice and live update.
- Render watchdog that restarts the shell if the graphics driver loses the GL
  context, plus a boot repair script.
- IPC control of the menus from the terminal or shortcuts.

## 4. Screenshot gallery

Screenshots on KDE Plasma with the Material style active:

### Desktop

![Full desktop on KDE Plasma](docs/screenshots/01-escritorio.png)

### Central application menu

![Central menu open with search and categories](docs/screenshots/02-menu-central.png)

### Smart Dock

![Dock with context menu for a grouped app](docs/screenshots/03-dock-contextual.png)

### Quick settings

![Quick settings panel](docs/screenshots/04-ajustes-rapidos.png)

### Calendar

![Calendar panel](docs/screenshots/05-calendario.png)

### Music

Compact mode:

![Music panel in compact mode](docs/screenshots/06-musica-compacto.png)

Normal mode:

![Music panel in normal mode](docs/screenshots/06-musica-normal.png)

### System monitor

![System monitor with historical graphs](docs/screenshots/07-monitor-sistema.png)

### Caparazón Shell Configs

![Caparazón Shell Configs panel](docs/screenshots/08-configs.png)

<!--
  PENDING SCREENSHOTS — upload to docs/screenshots/ and uncomment:

  09-menu-sesion.png   Session menu with the Japanese farewell.
  10-niri.png          Full desktop in the niri session (Alpha).

![Session menu](docs/screenshots/09-menu-sesion.png)
![Niri session](docs/screenshots/10-niri.png)
-->

## 5. Compatibility

Caparazón Shell has **two implementations** inside the same project:

| Implementation | Compositor | Status |
| --- | --- | --- |
| Caparazón Shell for KDE Plasma | KWin (Plasma 6, Wayland) | **Primary** |
| Caparazón Shell for Niri | niri ≥ 26.04 | **Alpha** (in development) |

Reference distributions:

| Distribution | Base | KDE Plasma | Niri |
| --- | --- | --- | --- |
| [Soplos Linux](https://soploslinux.com/) (Tyson) | Debian Testing | Tested | Tested |
| Other Debian Testing with Plasma 6 | Debian Testing | Potentially compatible | Potentially compatible |
| [PikaOS](https://www.pikaos.com/) 4 | Debian Sid | Tested | Tested |
| Other Debian Sid with Plasma 6 | Debian Sid | Potentially compatible | Potentially compatible |
| [Kubuntu 26.10](https://kubuntu.org/) | Ubuntu 26.10 | Tested | Tested |
| Other Ubuntu 26.10 with Plasma 6 | Ubuntu 26.10 | Potentially compatible | Potentially compatible |
| [CachyOS](https://cachyos.org/) (KDE edition) | Arch | In testing | Potentially compatible |
| [Fedora KDE](https://fedoraproject.org/kde/) 45 | Fedora | In testing | Untested |

- **Tested**: the shell installs and runs on that base as documented in this
  README.
- **In testing**: it already installs with the documentation of the others
  (section
  [7.5](#75-prepare-the-base-cachyos-arch-and-derivatives)) and users run it
  and report (the X11 app bugs come from CachyOS and are fixed), but the base
  is still being tested firsthand.
- **Potentially compatible**: meets the requirements (Qt 6, Quickshell 0.3+,
  Plasma 6 or niri 26.04) but has not been verified firsthand.

Requires Plasma 6 on Wayland (uses KWin, KGlobalAccel, Solid and kscreen). Does
not support Plasma 5 or X11.

## 6. Requirements and dependencies

Dependencies verified in the code, with the APT package that provides them and
their use inside the project.

### Prerequisites

- **KDE Plasma 6 on Wayland** (primary implementation) or **niri ≥ 26.04**
  (Alpha implementation). Does not work on X11 sessions.
- **Quickshell 0.3 or newer**: the engine that runs the shell.
- x86_64 architecture (the one used by the referenced external packages).

### Main dependencies

Necessary to run the shell correctly in any implementation.

| Tool | APT package | What it is used for in Caparazón |
| --- | --- | --- |
| `quickshell` | `quickshell` | QML engine: runs the whole shell |
| Qt QML modules | `qml6-module-qtquick-effects`, `qml6-module-qtquick-layouts`, `qml6-module-qtquick-shapes` | Effects (`MultiEffect`, shadows and glass), layouts and shapes (dock `Shape`). `quickshell` does **not** pull them in as a dependency |
| `python3` | `python3` | Google Calendar (`gcal.py`), spectrum (`spectrumfeed.py`), clipboard history, desktops daemon |
| `bash` / `coreutils` / `sed` / `awk` | already present on any system | Internal scripts (launcher, resource monitor, app launching) |
| Theme fonts | `fonts-noto-core` (Noto Sans Display, Noto Serif) and `fonts-noto-cjk` (Noto Sans CJK JP) | Interface typography and kanji for the pager and farewells |

### Functional dependencies

Without them the shell starts, but the associated functionality does not work.
If you want the full experience, install all of them.

| Tool | APT package | Functionality it enables | Implementation |
| --- | --- | --- | --- |
| `qdbus6` | `qdbus-qt6` | Power profile with Solid, logout, starting the desktops bridge | Plasma (and detection on niri) |
| `dbus-monitor` | `dbus-bin` | Watching desktop changes for the KWin bridge | Both |
| `gdbus` | `libglib2.0-bin` | KWin window actions and live global shortcut application | Plasma |
| `kscreen-doctor` | `libkscreen-bin` | Primary monitor and display status | Plasma |
| `kreadconfig6` / `kwriteconfig6` | `libkf6config-bin` | Reading KDE's accent and theme, theme synchronization, KWin night light | Plasma (and sync on niri) |
| `kbuildsycoca6` | `libkf6service-bin` | Refreshing the app cache after registering the shortcut; niri startup snippet | Both |
| `wl-paste` | `wl-clipboard` | Clipboard history (`wl-paste --watch`) | Both |
| `matugen` | `matugen` (Dux Labs repo on Debian/Ubuntu; see [Installation](#7-installation)) | Generates the Material 3 palettes for the dynamic theme | Plasma (`accent-theme` engine); on niri the shell uses its fallback palette |
| `inotifywait` | `inotify-tools` | Watcher for the `accent-theme` theme engine | Plasma |
| `flock` | `util-linux` | Lock for the updater and the history writer | Both |
| `git` | `git` | Cloning/updating the `accent-theme` engine and the updater itself | Both |
| `python3-dateutil` | `python3-dateutil` | Calendar recurrence expansion (weekly/monthly rules, `EXDATE`) | Both |
| `python3-gi` | `python3-gi` | Desktops daemon (`ezku-desktops-daemon.py` uses PyGObject/GLib) | Both |
| `curl` | `curl` | Weather (Open-Meteo) and IP geolocation in the profile panel | Both |
| `cava` | `cava` | Audio spectrum for the compact Music mode (`spectrumfeed.py` reads its FIFO) | Both |
| `mpv` | `mpv` | Notification and event sounds (XDG/KDE sound themes) | Both |
| `ddcutil` | `ddcutil` | External monitor brightness via DDC/CI | Both |
| `flatpak` | `flatpak` | Screen recording: `caparazon-wm` launches GPU Screen Recorder from Flathub (`flatpak install flathub com.dec05eba.gpu_screen_recorder`) | Both |
| `playerctl` | `playerctl` | Media keys (`XF86AudioPlay/Next/Prev`) in the niri `binds` block | Niri |
| `powerprofilesctl` | `power-profiles-daemon` | Power profile when the session is not Plasma | Niri (on Plasma, Solid handles it) |
| `wlsunset` | `wlsunset` | Night light outside KWin | Niri |
| `xdg-user-dir` | `xdg-user-dirs` | Destination folders for recordings and screenshots | Both |
| `spectacle` | `kde-spectacle` | Screenshots (on niri the compositor's native capture is used) | Plasma (included in Plasma; install only if your session is minimal) |

### Integration dependencies

Components that connect the shell with KDE Plasma, KWin and the desktop
services.

| Component | APT package | What for |
| --- | --- | --- |
| KWin + Plasma 6 | `plasma-workspace` (Plasma session) | Compositor, KGlobalAccel (`Meta` global shortcut), power services, accent color |
| `kwin` scripting | included in KWin | `KWinActiveTitle.js`, `KWinWindowAction.js` and `ezkudesktops` scripts that expose windows, desktops and actions |
| KDE Polkit agent | `polkit-kde-agent-1` | Authentication dialogs with Plasma styling (the niri dotfile starts `plasma-polkit-agent.service`) |
| PipeWire + WirePlumber | `pipewire`, `wireplumber` | Audio: volume meters, devices, recording audio |
| NetworkManager | `network-manager` | Shell network and Wi-Fi panel (`Quickshell.Networking`) |
| BlueZ | `bluez` | Bluetooth panel (`Quickshell.Bluetooth`) |
| XDG portals | Plasma: `xdg-desktop-portal-kde` (included) · Niri: `xdg-desktop-portal-gnome` | File chooser, printing, screenshots and app permissions |

### Optional dependencies

Only for specific features you may not need.

| Tool | APT package | Optional feature |
| --- | --- | --- |
| `wtype` | `wtype` (not in Debian; alternative below) | Paste the chosen emoji directly into the focused app (niri exposes the virtual keyboard protocol). Without it (or the alternative), the emoji is copied to the clipboard |
| `ydotool` | `ydotool` | Alternative to `wtype` for pasting the emoji in KWin, which does not expose that protocol |
| `steam`, `dolphin`, `flatpak`/Zen Browser, `waydroid` | per app | Example pins in the default dock; the dock works with any `.desktop` |
| `xdg-desktop-portal-gnome` + `gnome-keyring` | same packages | Desktop portal and keyring in niri sessions (see [Niri section](#10-caparazón-shell-for-niri--alpha)) |
| `waywallen-layer-shell` | external binary (release) | Waywallen animated wallpaper on niri (see [Niri section](#10-caparazón-shell-for-niri--alpha)) |

`wtype` has no package in Debian/Ubuntu; build it from
[wtype on GitHub](https://github.com/atx/wtype). Without it, the emoji is copied
to the clipboard.

## 7. Installation

This section documents the installation of the **primary implementation: KDE
Plasma**. The niri implementation is independent and has its own requirements:
see [Caparazón Shell for Niri — Alpha](#10-caparazón-shell-for-niri--alpha).

### 7.1 Required package repositories

**Quickshell** and **matugen** come from the **Dux Labs** repository (DMS
community):

- **Debian Testing / Sid**: OBS channel `home:duxlabs-dev:dux-repo`
  (`matugen`; on Debian Testing `quickshell` is already in the official
  repositories). On PikaOS they are in its own repositories.
- **Ubuntu 26.10 / Kubuntu 26.10**: PPA `ppa:duxlabs/dux-repo`.
- **Fedora**: COPR `duxlabs/dux-repo` (see
  [7.9](#79-prepare-the-base-fedora-kde)).
- **CachyOS / Arch**: none needed — `quickshell` and `matugen` are in the
  official repositories (extra).

Screen recording uses **GPU Screen Recorder** from Flathub
(`com.dec05eba.gpu_screen_recorder`).

### 7.2 Prepare the base: Debian Testing (Soplos Linux and derivatives)

```bash
# 1) Dux Labs repository (provides matugen)
sudo install -dm755 /etc/apt/keyrings
curl -fsSL https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Testing/Release.key \
  | gpg --dearmor | sudo tee /etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg >/dev/null
echo 'deb [signed-by=/etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg] https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Testing/ /' \
  | sudo tee /etc/apt/sources.list.d/dux-repo.list

# 2) Flathub (screen recording)
sudo apt install -y flatpak
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

# 3) Everything Caparazón Shell needs on KDE Plasma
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

# 4) Screen recorder (Flatpak)
flatpak install -y flathub com.dec05eba.gpu_screen_recorder
```

Notes:

- `plasma-workspace`, `kde-spectacle` and the Plasma portal already come with
  the desktop. `network-manager`, `bluez`, `pipewire` and `wireplumber` too,
  but they are listed for minimal installations.
- Do not install `power-profiles-daemon` on Plasma: powerdevil handles the
  profile and the two engines may fight over the CPU governor. It is only
  needed on [niri](#10-caparazón-shell-for-niri--alpha).

### 7.3 Prepare the base: Debian Sid (PikaOS and derivatives)

PikaOS ships `quickshell` and `matugen` in its own repositories. If your base
is pure Debian Sid (or another derivative without those packages), add the Dux
Labs OBS channel for `Debian_Unstable`:

```bash
# 1) Dux Labs repository (provides matugen)
sudo install -dm755 /etc/apt/keyrings
curl -fsSL https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Unstable/Release.key \
  | gpg --dearmor | sudo tee /etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg >/dev/null
echo 'deb [signed-by=/etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg] https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Unstable/ /' \
  | sudo tee /etc/apt/sources.list.d/dux-repo.list

# 2) Flathub (screen recording)
sudo apt install -y flatpak
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

# 3) Everything Caparazón Shell needs on KDE Plasma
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

# 4) Screen recorder (Flatpak)
flatpak install -y flathub com.dec05eba.gpu_screen_recorder
```

### 7.4 Prepare the base: Ubuntu 26.10 (Kubuntu 26.10 and derivatives)

Tested on Kubuntu 26.10 with KDE Plasma and with the niri session from
[section 10](#10-caparazón-shell-for-niri--alpha).

```bash
# 1) Dux Labs PPA (provides quickshell and matugen; supports 26.04 and 26.10)
sudo add-apt-repository -y ppa:duxlabs/dux-repo

# 2) Flathub (screen recording)
sudo apt install -y flatpak
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

# 3) Everything Caparazón Shell needs on KDE Plasma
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

# 4) Screen recorder (Flatpak)
flatpak install -y flathub com.dec05eba.gpu_screen_recorder
```

Notes:

- The recorder runs **via Flatpak** (`flatpak run
  com.dec05eba.gpu_screen_recorder`); the `gpu-screen-recorder` package from
  `universe` is not used by the shell.
- `kde-spectacle` ships with Kubuntu; add it if your installation is minimal.

### 7.5 Prepare the base: CachyOS (Arch and derivatives)

**In testing**: CachyOS ships Quickshell and Matugen in its official
repositories (extra), so the installation is as direct as on the APT bases.
User reports arrive from here (the XAUTHORITY fix for X11 apps was born from
them), but the base is not yet verified firsthand.

The Dux Labs repository is not needed: `quickshell` and `matugen` are in
extra.

```bash
# 1) Flathub (screen recording)
sudo pacman -S --needed flatpak
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

# 2) Everything Caparazón Shell needs on CachyOS
sudo pacman -S --needed \
  quickshell qt6-declarative \
  dbus glib2 wl-clipboard \
  python python-dateutil python-gobject \
  matugen inotify-tools util-linux git curl \
  xdg-utils xdg-user-dirs procps-ng \
  ddcutil cava mpv \
  networkmanager bluez pipewire pipewire-pulse wireplumber \
  noto-fonts noto-fonts-cjk

# 3) Screen recorder (Flatpak)
flatpak install -y flathub com.dec05eba.gpu_screen_recorder
```

Notes:

- The KDE edition of CachyOS already ships Plasma: `qdbus6`, `kscreen-doctor`,
  `kreadconfig6`/`kwriteconfig6`, `kbuildsycoca6`, `spectacle` and the KDE
  portal come with the desktop.
- On a minimal installation without Plasma, add the KDE tools and the portal:
  `sudo pacman -S --needed kconfig kservice kscreen libkscreen qt6-tools dbus
  glib2 spectacle xdg-desktop-portal-kde` (`kconfig` provides
  `kreadconfig6`/`kwriteconfig6`, `kservice` provides `kbuildsycoca6`,
  `kscreen`/`libkscreen` provide `kscreen-doctor` and `qt6-tools` provides
  `qdbus6`).
- Do not install `power-profiles-daemon` on Plasma: the profile is handled by
  powerdevil, same as on the other distros. It is only needed on niri (see
  [section 10](#10-caparazón-shell-for-niri--alpha)).
- For the niri session, add `playerctl`, `wlsunset` and
  `power-profiles-daemon`.

### 7.6 Install Caparazón Shell

With the requirements ready, installation is a single command:

```bash
git clone https://github.com/ezku100/caparazon-shell.git
cd caparazon-shell
./install.sh
```

**What the installer does**:

1. Checks `quickshell`, `ddcutil` (external monitor brightness over DDC/CI)
   and `python3-dateutil`; if missing, prints the exact package command for
   your manager (`apt` or `pacman`).
2. Copies the shell to `~/.config/quickshell/caparazon` (reuses the existing
   copy if startup already points to it).
3. Installs the `caparazon-shell.service` user service, which starts with the
   session and restarts the shell if it crashes. The launcher
   (`scripts/caparazon-shell`) applies the scale and session environment.
4. Installs into `~/.local/bin` (`caparazon-wm`, `caparazon-shell-ipc`,
   `caparazon-shell-path`, watchdog, updater, `ezku-desktops` daemon) and the
   KWin script `ezkudesktops`.
5. Registers the **Meta** global shortcut in `kglobalshortcutsrc` (moves
   Plasma's launcher to `Alt+F1`). On niri the shortcuts live in the `binds`
   block.
6. Clones the [`accent-theme`](https://github.com/ezku100/accent-theme) engine,
   registers the templates for the six styles, generates the palettes and
   validates that no token is missing. On niri this is skipped and the shell
   uses its fallback palette.
7. Asks before copying the niri dotfile (only if
   `~/.config/niri/config.kdl` does not exist). On Plasma answer `n`.
8. Installs the automatic updater (`~/.config/caparazon/update.conf`).

Options:

```bash
./install.sh                # installs (asks before copying the niri dotfile)
./install.sh -y             # installs without asking (accepts the niri dotfile)
CAPARAZON_ASSUME_YES=1 ./install.sh   # equivalent, non-interactive
./install.sh desinstalar    # removes everything it installed
./install.sh help           # help
```

Variables: `CAPARAZON_COMPOSITOR=kde|niri` forces session detection;
`ACCENT_THEME_REPO` and `ACCENT_THEME_SOURCE` point to another theme engine.

To try it immediately:

```bash
quickshell -p ~/.config/quickshell/caparazon
```

On the next login it starts on its own. If you installed with Plasma already
open, restart KWin (or the session) so it picks up the global shortcut.

### 7.7 Manual global shortcut on KDE

The installer creates
`~/.local/share/applications/net.local.quickshell-2.desktop` and writes the
shortcut in `~/.config/kglobalshortcutsrc`, but KWin applies it when the
session restarts. If the **Meta** key still opens Plasma's launcher or does not
open the menu:

1. Open **System Settings → Keyboard → Shortcuts**, look for **Caparazon Menu**
   (section **System Services**) and assign **Meta**.
2. Change **Activate Application Launcher** (Plasma) from **Meta** to
   **Alt+F1** or remove its shortcut: KGlobalAccel does not trigger two actions
   with the same key.
3. If you prefer to edit it by hand, leave this in
   `~/.config/kglobalshortcutsrc`:

   ```ini
   [services][net.local.quickshell-2.desktop]
   _launch=Meta
   ```

   then run `kbuildsycoca6 --noincremental` and restart the session (or KWin).

The command the shortcut launches (useful for testing or creating the
`.desktop` if missing, with `X-KDE-GlobalAccel-CommandShortcut=true`):

```bash
quickshell -p ~/.config/quickshell/caparazon ipc call menu toggle
```

### 7.8 Troubleshooting

- **The shell does not appear after restarting.** Run the repair script from
  the clone; it fixes launcher permissions, rewrites the service pointing to
  the current folder, reloads systemd and restarts the shell leaving the report
  in `~/caparazon-repair.log`:

  ```bash
  bash scripts/caparazon-repair
  ```

- **View status and logs.**

  ```bash
  systemctl --user status caparazon-shell.service
  journalctl --user -u caparazon-shell.service -f
  ```

- **The service got locked out** due to repeated failures ("start request
  repeated too quickly"): `systemctl --user reset-failed caparazon-shell.service`
  and start it again.

- **No icons.** On Plasma, check that KDE's icon theme is installed. On niri,
  the shell uses `CAPARAZON_ICON_THEME` from the niri config; install
  `papirus-icon-theme` or choose another theme from Configs → *Icons*.

- **A specific feature is missing** (spectrum, recording, sounds, external
  monitor brightness…): check the
  [functional dependencies](#functional-dependencies) table; each row says
  which tool enables which feature.

### 7.9 Prepare the base: Fedora KDE

**In testing**: a contributor uses it on Fedora 45 with Plasma 6. Fedora ships older versions
of Quickshell (0.2) and Matugen (3); the shell needs Quickshell 0.3 and
Matugen 4, which are in the Dux Labs COPR.

```bash
# 1) Dux Labs COPR (provides quickshell and matugen)
sudo dnf copr enable duxlabs/dux-repo

# 2) Everything Caparazón Shell needs on KDE Plasma
sudo dnf install \
  quickshell matugen qt6-qtdeclarative \
  dbus-tools glib2 wl-clipboard \
  python3 python3-dateutil python3-gobject \
  inotify-tools util-linux git curl \
  xdg-utils xdg-user-dirs procps-ng \
  kf6-kconfig kf6-kservice libkscreen qt6-qttools \
  ddcutil cava mpv flatpak \
  google-noto-sans-fonts google-noto-serif-fonts google-noto-sans-cjk-vf-fonts

# 3) Screen recorder (Flatpak)
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install -y flathub com.dec05eba.gpu_screen_recorder
```

Then continue with [7.6](#76-install-caparazón-shell).

Notes:

- Matugen 4 changes its output compared to version 3: if you have scripts of
  your own that use it, check them before upgrading.
- On Fedora `qdbus6` is called `qdbus-qt6` (package `qt6-qttools`); the shell
  recognizes both names.

## 8. Customization and configuration

Almost everything is adjusted from the shell itself, in **Caparazón Shell
Configs** (kanji 猫) in the secondary menu. The files the shell writes are
readable JSON in `~/.config/caparazon/`:

| File | Content |
| --- | --- |
| `display.json` | Bar position (`barPosition`) and dock position (`dockPosition`), which screens show bar and dock, anchored bar |
| `dock.json` | Pinned dock (`dockPinned`) and pinned apps |
| `hidden-apps.json` | Apps hidden from the menu (`Ctrl+H` shows them) |
| `tray.json` | Collapsed or expanded tray |
| `style.json` | Active color style (Material, OLED, Perla, Ghost, Mamba Negra, Liquid Glass) |
| `scale.env` | Interface scale (`QT_SCALE_FACTOR`, chosen with the scale selector) |
| `sound.json` | Event sounds switch and notification volume |
| `calendar.json` | Connected Google calendars (iCal addresses; permissions 600) |
| `weather.json` | Coordinates for weather (if missing, geolocated once by IP) |
| `record.json` | Recording options (resolution, fps, cursor, codec, audio) |
| `update.conf` | Clone path, branch and active copy for the updater |

In `~/.cache/caparazon/` live the generated palettes (`colors.json` and the
ones for each style), clipboard history, calendar and weather cache, and the
updater log (`update.log`).

### Positions and monitors

- **Bar**: top or bottom, per screen (primary and secondary separately).
- **Dock**: four edges; on the sides it becomes a column. Pinned or hidden
  (slides out when the pointer approaches).
- The primary monitor is resolved by `caparazon-wm primary-output` (kscreen
  priority on Plasma, niri outputs on niri).
- The bar cannot be turned off on all screens (it is the entry to the panels);
  the dock can. Where the bar is off, its menus still open from the dock or
  shortcuts.

### Interface scale

Configs → *Scale* applies a factor (`0.5`–`1.5`) in
`~/.config/caparazon/scale.env` and reloads the systemd service, which reads it
as an `EnvironmentFile`. If the file is missing, it starts at scale 1.

### Theme and color styles

- The palette is generated by the `accent-theme` engine from KDE's accent
  color; the shell only reads `~/.cache/caparazon/colors.json` (live reload).
- Five styles switchable live in Configs → *Appearance*.
- Engine status: `~/.local/bin/accent-theme doctor`.
- On niri, icon and cursor themes are changed from Configs
  (`caparazon-wm icon-theme --set Papirus`, `caparazon-wm cursor-theme --set …`);
  watching `kdeglobals` propagates KDE theme changes to niri and GTK.

### Power profile

The battery chip changes the profile with the wheel; manually:

```bash
caparazon-wm power-profile               # current status (JSON)
caparazon-wm power-profile --set balanced
```

On Plasma it uses Solid (powerdevil) and on niri `power-profiles-daemon`; it
only cycles through the profiles the engine declares available on your
hardware.

Plasma's automatic screen locking has its own command:

```bash
caparazon-wm screen-lock                 # current status (JSON)
caparazon-wm screen-lock --set off
caparazon-wm screen-lock --timeout 15    # minutes
```

### Google Calendar

1. On [calendar.google.com](https://calendar.google.com/calendar/settings),
   go to **Integrate calendar** and copy the **Secret address in iCal format**
   (`…/basic.ics`). Treat it like a password.
2. In the shell: secondary menu → **Calendar** → **G** button.
3. **Paste** takes the address from the clipboard; give it a name and color
   and **Save**.

15-minute cache in `~/.cache/caparazon/calendar/`; without network it shows the
last seen items. Read-only: it does not create or edit events.

### Music

- Cover art comes from MPRIS; for YouTube videos, from the video thumbnail
  (`xesam:url`).
- The wheel switches players; compact mode (⛶ button) leaves the large cover
  with vinyl and the `cava` spectrum.
- **Configs → Music** selects the background visualizer (or turns it off):
  **bars**, **waves** or **solid** rise from the bottom edge and fill the
  bottom quarter of the primary screen across its full width, over the
  wallpaper and behind the bar, dock and windows. The solid style uses thin,
  closely packed opaque bars with the compact mode gradient; each bar uses
  its own spectrum band and moves independently, grows upward only with no
  visible rounding at the bottom edge. They disappear entirely on pause or
  silence. It only draws and runs `cava` while music is playing.
- The mode and visualizer choices are remembered in
  `~/.cache/caparazon/music-panel.json`.

## 9. Updates and maintenance

The shell updates itself:

- Every hour (and 20 s after starting) it checks GitHub. If there are new
  commits, a chip with a red dot appears next to the clock.
- Clicking it opens Configs → **Update now**, which pulls the changes, runs
  `install.sh` and restarts the shell in a transient unit (`caparazon-update`).
- **Check for updates** queries immediately and shows the result in the row.
- If the clone has uncommitted local changes, the button is grayed out. Each
  attempt is logged in `~/.cache/caparazon/update.log`.

Manually:

```bash
cd caparazon-shell
git pull --ff-only
./install.sh
```

To uninstall:

```bash
./install.sh desinstalar
```

Removes the installed copy, the systemd service, the binaries in
`~/.local/bin`, the KWin script, the global shortcut and the theme engine
registration. It does not touch your configuration or the niri dotfile.

## 10. Caparazón Shell for Niri — Alpha

> **Status: ALPHA.** In active development; may change without notice. It is
> the same shell adapted to the [niri](https://github.com/YaLTeR/niri)
> compositor (≥ 26.04).

Caparazón Shell for Niri uses `niri msg --json` IPC instead of D-Bus/KWin,
shortcuts live in the niri dotfile and the shell fixes the icon theme.

| | KDE Plasma | Niri (Alpha) |
| --- | --- | --- |
| Status | Primary | Alpha |
| Detection | `caparazon-wm detect` → `kwin` | `caparazon-wm detect` → `niri` |
| Dynamic theme | `accent-theme` engine + matugen | Fallback Material palette (the engine is Plasma-exclusive); KDE→niri/GTK theme sync via `kde-theme-sync` |
| Shortcuts | `kglobalshortcutsrc` (`Meta`) | `binds` block in the dotfile |
| Desktops and windows | KWin scripts + `org.ezku.Desktops` | Native niri IPC |
| Second click on the dock | Minimizes | Does not minimize (niri does not expose minimize over IPC; first click always focuses) |
| Screenshots | `spectacle` | Native niri capture |

Compatible distributions are the same reference bases from the
[compatibility section](#5-compatibility); only the requirements change.

### Niri-specific requirements and dependencies

Part of the common setup is already prepared with the commands from
[section 7](#7-installation) (Quickshell, QML modules, calendar, Flathub,
fonts…). What changes on niri is the compositor and its session layer:

| Component | Package / source | What for |
| --- | --- | --- |
| `niri` ≥ 26.04 | Dux Labs repository (Debian/Ubuntu) or your distro's repos | Compositor. Pulls in `xwayland-satellite` for X11 apps |
| `playerctl` | `playerctl` | Media keys in the `binds` block |
| `power-profiles-daemon` | `power-profiles-daemon` | Power profile (there is no powerdevil on niri) |
| `papirus-icon-theme` | `papirus-icon-theme` | Default icon theme on niri |
| `wlsunset` | `wlsunset` | Night light outside KWin |
| `xdg-desktop-portal-gnome` | `xdg-desktop-portal-gnome` (with `--no-install-recommends`) | File chooser, screenshots and permissions |
| `gnome-keyring` | `gnome-keyring` | Secret portal |
| `polkit-kde-agent-1` | `polkit-kde-agent-1` | Authentication dialogs (`plasma-polkit-agent.service`) |
| `kitty` | `kitty` | Terminal for `Mod+Return` (change it for yours) |
| `waywallen-layer-shell` | [waywallen-display release](https://github.com/waywallen/waywallen-display/releases) → `~/.local/bin` | Waywallen animated background (manual release) |

The Dux Labs repository is the same as in section 7; if you already added it
for `matugen`, you only need the packages:

```bash
# Debian Testing (Soplos and derivatives): Dux Labs OBS channel
sudo install -dm755 /etc/apt/keyrings
curl -fsSL https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Testing/Release.key \
  | gpg --dearmor | sudo tee /etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg >/dev/null
echo 'deb [signed-by=/etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg] https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Testing/ /' \
  | sudo tee /etc/apt/sources.list.d/dux-repo.list

# Debian Sid (PikaOS and derivatives): same recipe with Debian_Unstable
#   .../home:/duxlabs-dev:/dux-repo/Debian_Unstable/Release.key
# Ubuntu 26.10 / Kubuntu 26.10: PPA
#   sudo add-apt-repository -y ppa:duxlabs/dux-repo

sudo apt update
sudo apt install -y \
  niri playerctl power-profiles-daemon papirus-icon-theme wlsunset kitty \
  polkit-kde-agent-1 gnome-keyring
sudo apt install -y --no-install-recommends xdg-desktop-portal-gnome

# Waywallen background (optional): manual release
tar -xzf waywallen-layer-shell-<version>-<arch>.tar.gz
install -Dm755 waywallen-layer-shell-<version>-<arch>/waywallen-layer-shell ~/.local/bin/
```

`--no-install-recommends` avoids pulling in `gnome-shell`,
`gnome-settings-daemon` and `papers`.

If you also use Plasma, install `power-profiles-daemon` only if you are going
to use niri daily: powerdevil and this daemon may fight over the CPU governor.

### Installation on niri

The same `./install.sh` detects the niri session and adapts everything:

- Does not install `accent-theme` (Plasma-exclusive); uses the default
  Material palette.
- Does not touch `kglobalshortcutsrc`: shortcuts live in the dotfile's `binds`
  block.
- Asks before copying the dotfile to `~/.config/niri/config.kdl` and only if it
  does not exist (`./install.sh -y` accepts without asking; if one already
  exists, it suggests `diff`).
- Adjusts the icon theme in the niri config if the pointed theme does not exist
  (chooses among KDE's, `Papirus-Dark`, `Tela-circle-dark`, `Adwaita` and
  `breeze`).
- Validates the dotfile with `niri validate`.

Session startup is covered by `integration/niri/config.d/50-startup.kdl`:
imports the environment for systemd, rebuilds the app cache
(`kbuildsycoca6`), starts the Waywallen background if installed, lone-column
maximization (`niri-solo-maximize`), the KDE polkit agent and the GNOME portal.

### Application theme on niri

On niri there is no Plasma to repaint GTK and Qt. The `accent-theme` engine
generates the palette from the Waywallen wallpaper and writes the colors for
GTK 3/4, Qt and `kdeglobals`. The wallpaper watcher is the `accent-theme`
engine, which applies the palette without going through the shell; icon or
cursor theme changes in KDE are read from `kdeglobals` and propagated to niri
and GTK.

```bash
caparazon-wm theme status      # automatic theme status (JSON)
caparazon-wm kde-theme-sync    # brings KDE themes to niri and GTK
```

The installer copies the application templates (GTK 3/4, Qt5/Qt6 via
`qt5ct`/`qt6ct` and Kvantum) to `~/.config/caparazon/app-theme/`. The commands
`caparazon-wm app-theme` and `caparazon-wm app-theme --set <token>` write the
palette to specific apps (cava, ghostty, kitty, konsole, Steam, Zen, Kate,
Heroic) for diagnostics and scripts; the **Niri configs** panels no longer use
them.

### Keyboard shortcuts on niri

They come in `integration/niri/config.d/70-binds.kdl`:

| Shortcut | Action |
| --- | --- |
| `Mod+Space` or `Mod+D` | Central application menu |
| `Mod+Shift+C` | Calendar (secondary menu) |
| `Mod+Shift+A` | Music panel |
| `Mod+Shift+M` | System monitor |
| `Mod+Shift+S` | Caparazón Shell Configs |
| `Mod+Shift+E` | Session menu |
| `Mod+Shift+P` | Turn off monitors |
| `Mod+Q` | Close active window |
| `Mod+1` … `Mod+9` | Go to desktop N |
| `Mod+Shift+1` … `Mod+Shift+9` | Move window to desktop N |
| `Mod+←` `→` `↑` `↓` | Move window (niri's orientation deliberately reversed) |
| `Mod+Ctrl+←` `→` `↑` `↓` | Move focus only |
| `Mod+Return` | Terminal (`kitty`) |
| `Mod+O` | Niri overview |
| `Mod+Shift+/` | Shortcut overlay |

The menus also open from the terminal or scripts with `caparazon-shell-ipc`:

```bash
caparazon-shell-ipc menu2 open configs     # Caparazón Shell Configs
caparazon-shell-ipc menu2 open energia     # energy and battery
caparazon-shell-ipc menu toggle            # central menu
caparazon-shell-ipc power toggle           # session menu
```

## 11. For developers

### Repository structure

```text
caparazon-shell/
├── shell.qml              # entry point: global services and state
├── modules/
│   ├── bar/               # bar, tray, pagers, meters, session menu
│   ├── dock/              # dock, pinned apps, music widget
│   ├── appmenu/           # central menu, emojis, clipboard, pins
│   ├── secondmenu/        # panels: calendar, music, system, configs…
│   ├── music/             # spectrum, covers, vinyl
│   ├── icons/             # icon resolution and theme watching
│   └── profile/           # user avatar and name
├── theme/                 # Material 3 tokens, palettes and styles
├── components/            # shared visual pieces
├── scripts/               # shell launcher, repair, sounds, lyrics
├── integration/
│   ├── bin/               # caparazon-wm, watchdog, updater, IPC
│   ├── kwin/              # KWin scripts (windows and desktops)
│   ├── niri/              # modular niri dotfile (config.d/)
│   ├── systemd/           # caparazon-shell.service user unit
│   ├── theme/             # accent-theme templates and descriptors
│   └── autostart/         # session startup bridges
├── assets/fonts/          # signature typography
├── tests/                 # pytest suite (QML, CLI and dotfile contracts)
└── install.sh
```

`shell.qml` creates a single instance of each service and distributes state to
the bars and docks of each monitor.

### Compositor integration

The shell never talks to the compositor directly: everything goes through
`caparazon-wm` (`integration/bin/caparazon-wm.py` → `~/.local/bin/caparazon-wm`),
which detects the session and dispatches to a KWin or niri backend:

```bash
caparazon-wm detect            # kwin | niri
caparazon-wm workspaces        # desktops (same JSON in both)
caparazon-wm windows           # active window: appId, title, appIds
caparazon-wm primary-output    # primary monitor
caparazon-wm window-action …   # dock click: focus / minimize / restore
caparazon-wm monitors          # output status; --apply persists changes
caparazon-wm power-profile     # power profile
caparazon-wm brightness        # laptop or external monitor (DDC/CI) brightness
caparazon-wm nightlight        # night light
caparazon-wm screenshot        # screenshot (native niri / spectacle)
caparazon-wm record            # recording with GPU Screen Recorder (Flatpak)
caparazon-wm icon-theme        # icon themes (niri) and KDE sync
caparazon-wm keyboard-layout   # keyboard language (niri)
caparazon-wm logout            # log out according to the compositor
```

The watchers (`watch-workspaces`, `watch-windows`) emit one JSON line per
event. On KWin the data travels through the compositor journal
(`journalctl -f`); on niri, through the IPC `event-stream`.

### Development loop

Quickshell reloads on save:

```bash
quickshell -p ~/Projects/caparazon-shell
journalctl --user -f _COMM=quickshell
```

The repository is the source of truth: edit and commit here. The installer
respects an existing copy and does not create a second one.

Tests with pytest (venv in `.venv`, utilities with `uv`):

```bash
uv run pytest -q                     # full suite
.venv/bin/pytest tests/test_menus_animacion.py -q   # one file
uv run ruff check                    # Python lint
niri validate -c integration/niri/config.kdl        # niri dotfile
```

## Credits

- Ideas adapted from
  [caelestia-dots/shell](https://github.com/caelestia-dots/shell) and
  [ladybug-me/caelestia-kde](https://github.com/ladybug-me/caelestia-kde).
- Dock and window management inspired by
  [ekremx25/quickshell](https://github.com/ekremx25/quickshell) (MIT).
- `niri`, `quickshell` and `matugen` are distributed for Debian and Ubuntu via
  the [Dux Labs repository](https://github.com/duxlabs-dev/dux-repo).

## 12. License

GPL-3.0. See [LICENSE](LICENSE).

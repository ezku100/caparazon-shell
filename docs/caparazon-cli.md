# `caparazon` — CLI unificado de Caparazón Shell

`caparazon` es el CLI de gestión del backend Go (`backend/cmd/caparazon`) para
instalar, diagnosticar y manejar Caparazón Shell. Se compila junto con el resto
del backend:

```sh
./scripts/build-backend.sh
./backend/bin/caparazon --help
```

Tras `./install.sh` queda instalado como `$BIN_DIR/caparazon` (normalmente
`~/.local/bin/caparazon`) y se desinstala junto con el resto de binarios.

Respeta `XDG_CONFIG_HOME`, `XDG_CACHE_HOME` y `XDG_DATA_HOME`; la configuración
vive en `$XDG_CONFIG_HOME/caparazon` y la caché en
`$XDG_CACHE_HOME/caparazon`.

## Comandos principales

| Grupo | Comandos |
| --- | --- |
| Información | `help`, `version`, `path [shell\|config\|cache\|repo]`, `status [--json]`, `doctor [--json]`, `check-update` |
| Instalación | `install [args...]`, `uninstall [--yes\|-y]` / `goodbye`, `update`, `repair` |
| Servicio | `restart`, `reload`, `start`, `stop`, `quit`, `logs [--lines N] [--follow]` |
| Menús e IPC | `menu [toggle\|open\|close]`, `panel [categoría\|toggle\|close]`, `power [toggle\|open\|close]`, `ipc <args...>`, `wm <args...>` |
| Apariencia | `style ...`, `wallpaper ...` |

### Ejemplos

```sh
caparazon status --json
caparazon doctor
caparazon style palette oled --no-restart
caparazon style profile frutiger-aero --no-restart
caparazon wallpaper list --json
caparazon wallpaper set ~/Pictures/fondo.png --transition fade --no-restart
caparazon panel fondos
caparazon logs --lines 50
```

## Detección de rutas

- **Repositorio**: `CAPARAZON_REPO`, `CAPARAZON_REPO`, `update.conf` en la
  configuración (`repo`), o el directorio actual/sus padres si contienen
  `install.sh` y `shell.qml`.
- **Shell viva**: unit `caparazon-shell.service`, autostart antiguo, ruta XDG
  `$XDG_CONFIG_HOME/quickshell/caparazon`, `caparazon-shell-path` y
  `update.conf` (`shell`).
- **Backend**: los binarios Go (`caparazon-wm`, `caparazon`, `caparazon-wallpaper`,
  `caparazon-kde-theme`, …) se instalan en `$BIN_DIR`; el CLI los resuelve desde
  `PATH` o desde `backend/bin` del repositorio.

## Notas

- `update` lee `update.conf` (`repo`, `branch`, `shell`), rechaza cambios
  locales rastreados con código 2, hace `git pull --ff-only origin <rama>`,
  ejecuta el instalador y reinicia el servicio si systemd está disponible.
- `style` reinicia la shell si el servicio está activo, salvo que se pase
  `--no-restart`; `wallpaper.json` además se recarga en caliente.
- `CAPARAZON_NO_SYSTEMCTL=1` evita ejecutar `systemctl --user` (útil en pruebas o
  entornos sin systemd).
- El atajo global del menú usa `caparazon-shell-ipc` con `menu toggle` (también
  acepta `abrir/cerrar/alternar` en español y `open/close/toggle` en inglés;
  `menu2 open <categoría>` admite categoría y `overlays close` cierra overlays).

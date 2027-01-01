#!/bin/bash
# Caparazon — instalador de la shell de escritorio.
#
#   ./install.sh [-y|--yes] [instalar|desinstalar]
#                             instala la shell, el puente de escritorios, el
#                             arranque automatico y el tema accent-theme
#   ./install.sh desinstalar  quita lo que instalo este script
#
# El instalador no exige KDE ni niri: se adapta a la sesion actual.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
SHELL_DIR="$CONFIG_HOME/quickshell/caparazon"
AUTOSTART_DIR="$CONFIG_HOME/autostart"
BIN_DIR="$HOME/.local/bin"
UPDATE_CONF="$CONFIG_HOME/caparazon/update.conf"
KWIN_DIR="$HOME/.local/share/kwin/scripts/ezkudesktops/contents/code"
APP_THEME_SOURCE_DIR="$REPO/integration/theme/app-theme"
APP_THEME_CONFIG_DIR="$CONFIG_HOME/caparazon/app-theme"

ACCENT_THEME_REPO="${ACCENT_THEME_REPO:-https://github.com/ezku100/accent-theme.git}"
ACCENT_THEME_SOURCE="${ACCENT_THEME_SOURCE:-$DATA_HOME/accent-theme/source}"
ACCENT_THEME_BIN="$BIN_DIR/accent-theme"
ACCENT_THEME_DESCRIPTOR="$REPO/integration/theme/accent-theme.toml"
ACCENT_THEME_DESCRIPTOR_OLED="$REPO/integration/theme/accent-theme-oled.toml"
ACCENT_THEME_DESCRIPTOR_PERLA="$REPO/integration/theme/accent-theme-perla.toml"
ACCENT_THEME_DESCRIPTOR_GHOST="$REPO/integration/theme/accent-theme-ghost.toml"
ACCENT_THEME_DESCRIPTOR_MAMBA_NEGRA="$REPO/integration/theme/accent-theme-mamba-negra.toml"
ACCENT_THEME_DESCRIPTOR_LIQUID_GLASS="$REPO/integration/theme/accent-theme-liquid-glass.toml"
ACCENT_THEME_DESCRIPTOR_COMIC="$REPO/integration/theme/accent-theme-comic.toml"
ACCENT_THEME_DESCRIPTOR_VIDRIO_MAMBA="$REPO/integration/theme/accent-theme-vidrio-mamba.toml"
ACCENT_THEME_DESCRIPTOR_TINTA_MAMBA="$REPO/integration/theme/accent-theme-tinta-mamba.toml"
ACCENT_THEME_DESCRIPTOR_CRISTAL_ANIME="$REPO/integration/theme/accent-theme-cristal-anime.toml"
ACCENT_THEME_DESCRIPTOR_MAMBA_ANIME="$REPO/integration/theme/accent-theme-mamba-anime.toml"
ACCENT_THEME_DESCRIPTOR_PIXEL="$REPO/integration/theme/accent-theme-pixel.toml"
ACCENT_THEME_DESCRIPTOR_PIXEL_MAMBA="$REPO/integration/theme/accent-theme-pixel-mamba.toml"
ACCENT_THEME_DESCRIPTOR_NEON="$REPO/integration/theme/accent-theme-neon.toml"
ACCENT_THEME_DESCRIPTOR_ACUARELA="$REPO/integration/theme/accent-theme-acuarela.toml"
ACCENT_THEME_DESCRIPTOR_ACUARELA_MAMBA="$REPO/integration/theme/accent-theme-acuarela-mamba.toml"
ACCENT_THEME_DESCRIPTOR_CRT="$REPO/integration/theme/accent-theme-crt.toml"
ACCENT_THEME_DESCRIPTOR_TELA="$REPO/integration/theme/accent-theme-tela.toml"
ACCENT_THEME_DESCRIPTOR_NEBULA="$REPO/integration/theme/accent-theme-nebula.toml"
ACCENT_THEME_DESCRIPTOR_NEVADA="$REPO/integration/theme/accent-theme-nevada.toml"
ACCENT_THEME_DESCRIPTOR_TELA_MAMBA="$REPO/integration/theme/accent-theme-tela-mamba.toml"
ACCENT_THEME_DESCRIPTOR_NEBULA_MAMBA="$REPO/integration/theme/accent-theme-nebula-mamba.toml"
ACCENT_THEME_DESCRIPTOR_NEVADA_MAMBA="$REPO/integration/theme/accent-theme-nevada-mamba.toml"
ACCENT_THEME_TOKENS="$REPO/integration/theme/required-tokens.txt"
ACCENT_THEME_TEMPLATE_DIR="$CONFIG_HOME/accent-theme/templates/caparazon-shell"
ACCENT_THEME_TEMPLATE_DIR_OLED="$CONFIG_HOME/accent-theme/templates/caparazon-shell-oled"
ACCENT_THEME_TEMPLATE_DIR_PERLA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-perla"
ACCENT_THEME_TEMPLATE_DIR_GHOST="$CONFIG_HOME/accent-theme/templates/caparazon-shell-ghost"
ACCENT_THEME_TEMPLATE_DIR_MAMBA_NEGRA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-mamba-negra"
ACCENT_THEME_TEMPLATE_DIR_LIQUID_GLASS="$CONFIG_HOME/accent-theme/templates/caparazon-shell-liquid-glass"
ACCENT_THEME_TEMPLATE_DIR_COMIC="$CONFIG_HOME/accent-theme/templates/caparazon-shell-comic"
ACCENT_THEME_TEMPLATE_DIR_VIDRIO_MAMBA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-vidrio-mamba"
ACCENT_THEME_TEMPLATE_DIR_TINTA_MAMBA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-tinta-mamba"
ACCENT_THEME_TEMPLATE_DIR_CRISTAL_ANIME="$CONFIG_HOME/accent-theme/templates/caparazon-shell-cristal-anime"
ACCENT_THEME_TEMPLATE_DIR_MAMBA_ANIME="$CONFIG_HOME/accent-theme/templates/caparazon-shell-mamba-anime"
ACCENT_THEME_TEMPLATE_DIR_PIXEL="$CONFIG_HOME/accent-theme/templates/caparazon-shell-pixel"
ACCENT_THEME_TEMPLATE_DIR_PIXEL_MAMBA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-pixel-mamba"
ACCENT_THEME_TEMPLATE_DIR_NEON="$CONFIG_HOME/accent-theme/templates/caparazon-shell-neon"
ACCENT_THEME_TEMPLATE_DIR_ACUARELA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-acuarela"
ACCENT_THEME_TEMPLATE_DIR_ACUARELA_MAMBA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-acuarela-mamba"
ACCENT_THEME_TEMPLATE_DIR_CRT="$CONFIG_HOME/accent-theme/templates/caparazon-shell-crt"
ACCENT_THEME_TEMPLATE_DIR_TELA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-tela"
ACCENT_THEME_TEMPLATE_DIR_NEBULA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-nebula"
ACCENT_THEME_TEMPLATE_DIR_NEVADA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-nevada"
ACCENT_THEME_TEMPLATE_DIR_TELA_MAMBA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-tela-mamba"
ACCENT_THEME_TEMPLATE_DIR_NEBULA_MAMBA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-nebula-mamba"
ACCENT_THEME_TEMPLATE_DIR_NEVADA_MAMBA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-nevada-mamba"
ACCENT_THEME_INSTALLED_DESCRIPTOR="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_OLED="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-oled.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_PERLA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-perla.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_GHOST="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-ghost.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_MAMBA_NEGRA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-mamba-negra.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_LIQUID_GLASS="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-liquid-glass.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_COMIC="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-comic.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_VIDRIO_MAMBA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-vidrio-mamba.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_TINTA_MAMBA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-tinta-mamba.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_CRISTAL_ANIME="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-cristal-anime.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_MAMBA_ANIME="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-mamba-anime.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_PIXEL="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-pixel.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_PIXEL_MAMBA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-pixel-mamba.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_NEON="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-neon.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_ACUARELA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-acuarela.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_ACUARELA_MAMBA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-acuarela-mamba.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_CRT="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-crt.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_TELA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-tela.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_NEBULA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-nebula.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_NEVADA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-nevada.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_TELA_MAMBA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-tela-mamba.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_NEBULA_MAMBA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-nebula-mamba.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_NEVADA_MAMBA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-nevada-mamba.toml"
ACCENT_THEME_PALETTES=(
    "$HOME/.cache/caparazon/colors.json"
    "$HOME/.cache/caparazon/colors-oled.json"
    "$HOME/.cache/caparazon/colors-perla.json"
    "$HOME/.cache/caparazon/colors-ghost.json"
    "$HOME/.cache/caparazon/colors-mamba-negra.json"
    "$HOME/.cache/caparazon/colors-liquid-glass.json"
    "$HOME/.cache/caparazon/colors-comic.json"
    "$HOME/.cache/caparazon/colors-vidrio-mamba.json"
    "$HOME/.cache/caparazon/colors-tinta-mamba.json"
    "$HOME/.cache/caparazon/colors-cristal-anime.json"
    "$HOME/.cache/caparazon/colors-mamba-anime.json"
    "$HOME/.cache/caparazon/colors-pixel.json"
    "$HOME/.cache/caparazon/colors-pixel-mamba.json"
    "$HOME/.cache/caparazon/colors-neon.json"
    "$HOME/.cache/caparazon/colors-acuarela.json"
    "$HOME/.cache/caparazon/colors-acuarela-mamba.json"
    "$HOME/.cache/caparazon/colors-crt.json"
    "$HOME/.cache/caparazon/colors-tela.json"
    "$HOME/.cache/caparazon/colors-tela-mamba.json"
)
# Dependencias que hacen falta en cualquier compositor.
REQUIRED_THEME_DEPENDENCIES=(matugen python3 inotifywait flock git)
# kreadconfig6 viene de KDE Frameworks: solo se exige en sesiones Plasma.
KDE_ONLY_THEME_DEPENDENCIES=(kreadconfig6)
# Fedora trae quickshell y matugen anteriores a los que pide la shell.
FEDORA_COPR="avengemedia/danklinux"
THEME_DNF_PACKAGES="matugen python3 inotify-tools util-linux kf6-kconfig git"
THEME_APT_PACKAGES="matugen python3 inotify-tools util-linux libkf6config-bin git"
CALENDAR_APT_PACKAGES="python3 python3-dateutil"
NIRI_RUNTIME_APT_PACKAGES="playerctl"
WAYWALLEN_LAYER_SHELL_RELEASES="https://github.com/waywallen/waywallen-display/releases/latest"
MENU_SHORTCUT_ID="net.local.quickshell-2"
MENU_SHORTCUT_KEY="Meta"
# 1 solo si KGlobalAccel confirma en vivo que Meta es de Caparazon.
META_SHORTCUT_VERIFIED=0
MENU_SHORTCUT_SECTION="[services][${MENU_SHORTCUT_ID}.desktop]"
MENU_SHORTCUT_PATTERN="^\[services\]\[${MENU_SHORTCUT_ID//./\\.}\.desktop\]$"

usage() {
    cat <<EOF
Uso: $(basename "$0") [-y|--yes] [instalar|desinstalar]

  instalar     Copia la shell a $SHELL_DIR, instala el puente de
               escritorios, registra el arranque automatico y conecta el
               tema accent-theme con la paleta dinamica.
  desinstalar  Quita lo que instalo este script.

Opciones:
  -y, --yes    No preguntar nada: acepta copiar el dotfile de niri.
               (tambien se puede con CAPARAZON_ASSUME_YES=1)

Notas:
  En Plasma instala el motor accent-theme (necesita kreadconfig6).
  En niri se lo salta y usa la paleta Material por defecto de la shell.
EOF
}

# Compositor de la sesion actual: kde, niri o unknown.
current_compositor() {
    if [ -n "${CAPARAZON_COMPOSITOR:-}" ]; then
        printf '%s\n' "$CAPARAZON_COMPOSITOR"
        return 0
    fi
    case "${XDG_CURRENT_DESKTOP:-}" in
        *KDE*) printf 'kde\n'; return 0 ;;
        *niri*) printf 'niri\n'; return 0 ;;
    esac
    if pgrep -x plasmashell >/dev/null 2>&1; then
        printf 'kde\n'
        return 0
    fi
    if pgrep -x niri >/dev/null 2>&1; then
        printf 'niri\n'
        return 0
    fi
    printf 'unknown\n'
}

is_kde_session() {
    [ "$(current_compositor)" = "kde" ]
}

# Pregunta al usuario. Sin terminal o con -y responde "si" para no romper
# las instalaciones no interactivas.
confirm() {
    local question="$1"
    local answer=""
    if [ "${ASSUME_YES:-0}" = "1" ]; then
        return 0
    fi
    printf '%s [S/n] ' "$question"
    if ! read -r answer; then
        printf '\n'
        return 0
    fi
    case "$answer" in
        [nN]*) return 1 ;;
        *) return 0 ;;
    esac
}

require_quickshell() {
    if ! command -v quickshell >/dev/null 2>&1; then
        echo "AVISO: quickshell no esta en el PATH." >&2
        echo "       En PikaOS/Debian/Ubuntu: sudo apt install quickshell" >&2
        echo "       En CachyOS/Arch: sudo pacman -S quickshell" >&2
        echo "       En Fedora: sudo dnf copr enable $FEDORA_COPR && sudo dnf install quickshell" >&2
        echo "       Continuando con la instalacion de archivos." >&2
    fi
}

# El brillo de monitores externos (DDC/CI) lo lanza caparazon-wm con
# ddcutil. No es bloqueante: sin él la shell arranca, pero el brillo
# externo no responde. El paquete se llama igual en todas las distros.
require_brightness_dependencies() {
    if ! command -v ddcutil >/dev/null 2>&1; then
        echo "AVISO: falta ddcutil; el brillo de monitores externos (DDC/CI) no funcionara."
        echo "       En PikaOS/Debian/Ubuntu: sudo apt install ddcutil"
        echo "       En CachyOS/Arch: sudo pacman -S ddcutil"
        echo "       En Fedora: sudo dnf install ddcutil"
    fi
}

require_theme_dependencies() {
    local missing=()
    local dependency
    for dependency in "${REQUIRED_THEME_DEPENDENCIES[@]}"; do
        command -v "$dependency" >/dev/null 2>&1 || missing+=("$dependency")
    done
    if [ "${#missing[@]}" -gt 0 ]; then
        echo "ERROR: faltan dependencias del tema: ${missing[*]}" >&2
        echo "       En PikaOS: sudo apt install $THEME_APT_PACKAGES" >&2
        echo "       En Fedora: sudo dnf copr enable $FEDORA_COPR && sudo dnf install $THEME_DNF_PACKAGES" >&2
        exit 1
    fi
}

require_kde_theme_dependencies() {
    local missing=()
    local dependency
    for dependency in "${KDE_ONLY_THEME_DEPENDENCIES[@]}"; do
        command -v "$dependency" >/dev/null 2>&1 || missing+=("$dependency")
    done
    if [ "${#missing[@]}" -gt 0 ]; then
        echo "ERROR: faltan dependencias de KDE para el tema: ${missing[*]}" >&2
        echo "       En PikaOS: sudo apt install $THEME_APT_PACKAGES" >&2
        echo "       En Fedora: sudo dnf copr enable $FEDORA_COPR && sudo dnf install $THEME_DNF_PACKAGES" >&2
        exit 1
    fi
}

require_calendar_dependencies() {
    if ! python3 -c "import dateutil" >/dev/null 2>&1; then
        echo "ERROR: falta python3-dateutil para el calendario de Google." >&2
        echo "       En PikaOS: sudo apt install $CALENDAR_APT_PACKAGES" >&2
        echo "       En Fedora: sudo dnf install $CALENDAR_APT_PACKAGES" >&2
        exit 1
    fi
}

# Dependencias que sólo usa la sesión niri. No son bloqueantes: sin ellas la
# shell arranca, pero se pierden las teclas multimedia y el fondo de Waywallen.
require_niri_runtime_dependencies() {
    if ! command -v playerctl >/dev/null 2>&1; then
        echo "AVISO: las teclas multimedia de niri necesitan playerctl."
        echo "       En PikaOS: sudo apt install $NIRI_RUNTIME_APT_PACKAGES"
        echo "       En Fedora: sudo dnf install $NIRI_RUNTIME_APT_PACKAGES"
    fi
    if ! command -v waywallen-layer-shell >/dev/null 2>&1; then
        echo "AVISO: el fondo de pantalla de Waywallen en niri necesita waywallen-layer-shell."
        echo "       Descarga el release para tu arquitectura de:"
        echo "       $WAYWALLEN_LAYER_SHELL_RELEASES"
        echo "       e instálalo en ~/.local/bin/waywallen-layer-shell."
    fi
}

install_shell() {
    echo "Instalando la shell en $SHELL_DIR"
    if [ -d "$REPO/.git" ]; then
        echo "Actualizando el repositorio local"
        git -C "$REPO" pull --ff-only
    fi
    mkdir -p "$SHELL_DIR"
    cp -r "$REPO/shell.qml" "$REPO/modules" "$REPO/theme" \
        "$REPO/components" "$REPO/assets" "$SHELL_DIR/"
    # El lanzador lo ejecuta systemd como ExecStart. Sin el, el servicio
    # falla con 203/EXEC, entra en bucle de reinicios y systemd lo bloquea
    # ("start of the service was attempted too often").
    mkdir -p "$SHELL_DIR/scripts"
    install -m755 "$REPO/scripts/caparazon-shell" "$SHELL_DIR/scripts/caparazon-shell"
}

install_bridge() {
    echo "Instalando el puente de escritorios"
    mkdir -p "$BIN_DIR" "$KWIN_DIR"
    install -m755 "$REPO/integration/bin/ezku-desktops-bootstrap.sh" "$BIN_DIR/"
    install -m755 "$REPO/integration/bin/ezku-desktops-daemon.py" "$BIN_DIR/"
    install -m755 "$REPO/integration/bin/caparazon-guardian.sh" "$BIN_DIR/"
    install -m755 "$REPO/integration/bin/caparazon-wm.py" "$BIN_DIR/caparazon-wm"
    install -m755 "$REPO/integration/bin/caparazon-shell-ipc.sh" "$BIN_DIR/caparazon-shell-ipc"
    install -m755 "$REPO/integration/bin/caparazon-shell-path.sh" "$BIN_DIR/caparazon-shell-path"
    install -m755 "$REPO/integration/bin/niri-solo-maximize" "$BIN_DIR/"
    install -m644 \
        "$REPO/integration/kwin/ezkudesktops/contents/code/main.js" \
        "$KWIN_DIR/main.js"
}

install_app_theme_assets() {
    mkdir -p "$APP_THEME_CONFIG_DIR/templates" "$APP_THEME_CONFIG_DIR/templates.d"
    cp -Rf "$APP_THEME_SOURCE_DIR/templates/." "$APP_THEME_CONFIG_DIR/templates/"
    cp -Rf "$APP_THEME_SOURCE_DIR/templates.d/." "$APP_THEME_CONFIG_DIR/templates.d/"
}

install_niri_config() {
    # Sólo si no hay config de niri: nunca pisar ~/.config/niri/config.kdl.
    local source="$REPO/integration/niri/config.kdl"
    local target="$CONFIG_HOME/niri/config.kdl"
    if [ ! -f "$source" ]; then
        return 0
    fi
    if [ -e "$target" ]; then
        echo "AVISO: $target ya existe; no se sobreescribe."
        echo "       Diff con el dotfile del repo:"
        echo "       diff -u '$target' '$source'"
        return 0
    fi
    if ! command -v niri >/dev/null 2>&1; then
        echo "AVISO: no se detecto niri en el PATH; el dotfile queda listo por si lo instalas."
    fi
    if ! confirm "Copiar el dotfile de niri a $target?"; then
        echo "       Se omite el dotfile de niri. Copialo a mano con:"
        echo "       install -Dm644 '$source' '$target'"
        return 0
    fi
    echo "Instalando el dotfile de niri en $target"
    mkdir -p "$(dirname "$target")"
    install -m644 "$source" "$target"
    # El config incluye config.d/: el borde lo publica accent-theme ahí.
    local snippets="$REPO/integration/niri/config.d"
    if [ -d "$snippets" ]; then
        mkdir -p "$CONFIG_HOME/niri/config.d"
        install -m644 "$snippets"/*.kdl "$CONFIG_HOME/niri/config.d/"
    fi
    if command -v niri >/dev/null 2>&1; then
        niri validate -c "$target"
    fi
}

# Elige el tema de iconos que debe usar la shell en niri.
#
# Si el config ya fija un tema y ese tema está instalado, se respeta (aunque
# viva en un snippet incluido). Si no, se prueba el tema de KDE, luego
# Papirus-Dark y luego los temas habituales: el primero instalado gana. Así el
# instalador nunca deja la shell con un tema inexistente (p. ej. Reversal-dark)
# y, cuando hay KDE, la shell sigue el mismo tema que el escritorio.
resolve_niri_icon_theme() {
    local state="$1"
    local kde_theme="${2:-}"
    python3 - "$state" "$kde_theme" <<'PY'
import json
import sys

try:
    state = json.loads(sys.argv[1])
except json.JSONDecodeError:
    raise SystemExit(0) from None
kde_theme = sys.argv[2].strip()
themes = set(state.get("themes", []))
current = state.get("current", "")
if state.get("configured") and current in themes:
    raise SystemExit(0)
for candidate in (kde_theme, "Papirus-Dark", "Tela-circle-dark", "Adwaita", "breeze"):
    if candidate and candidate in themes:
        print(candidate)
        raise SystemExit(0)
if themes:
    print(sorted(themes)[0])
PY
}

install_niri_icon_theme() {
    # El tema de iconos lo fija el config de niri. En Plasma lo pone KDE y no
    # se toca nada: aquí sólo es para niri, donde nadie lo configura y la shell
    # se quedaría sin iconos. Si el config ya trae un tema que no existe (p. ej.
    # un dotfile viejo con Reversal-dark), se sustituye por uno instalado.
    if is_kde_session; then
        return 0
    fi
    local target="$CONFIG_HOME/niri/config.kdl"
    if [ ! -f "$target" ]; then
        return 0
    fi
    local cli="$REPO/integration/bin/caparazon-wm.py"
    local state kde_theme chosen
    if ! state="$(python3 "$cli" icon-theme 2>/dev/null)"; then
        echo "AVISO: no se pudo leer el tema de iconos de niri."
        return 0
    fi
    kde_theme=""
    if command -v kreadconfig6 >/dev/null 2>&1; then
        kde_theme="$(kreadconfig6 --file kdeglobals --group Icons --key Theme \
            2>/dev/null || true)"
    fi
    chosen="$(resolve_niri_icon_theme "$state" "$kde_theme" 2>/dev/null || true)"
    if [ -z "$chosen" ]; then
        return 0
    fi
    if python3 "$cli" icon-theme --set "$chosen" 2>/dev/null; then
        echo "Tema de iconos de niri: $chosen"
    else
        echo "AVISO: no se pudo aplicar el tema de iconos '$chosen'."
    fi
}

update_branch() {
    local dir="$1"
    local branch
    branch="$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
    if [ -n "$branch" ] && [ "$branch" != "HEAD" ]; then
        printf '%s\n' "$branch"
        return 0
    fi
    branch="$(git -C "$REPO" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
    if [ -n "$branch" ] && [ "$branch" != "HEAD" ]; then
        printf '%s\n' "$branch"
        return 0
    fi
    printf 'main\n'
}

install_updater() {
    local shell_path="$1"
    local update_repo=""
    if [ -d "$REPO/.git" ]; then
        update_repo="$REPO"
    fi
    echo "Instalando el actualizador"
    mkdir -p "$BIN_DIR" "$(dirname "$UPDATE_CONF")"
    install -m755 "$REPO/integration/bin/caparazon-update-check.sh" "$BIN_DIR/"
    install -m755 "$REPO/integration/bin/caparazon-update.sh" "$BIN_DIR/"
    printf '{\n  "repo": "%s",\n  "branch": "%s",\n  "shell": "%s"\n}\n' \
        "$update_repo" "$(update_branch "$shell_path")" "$shell_path" \
        > "$UPDATE_CONF"
}

install_scale() {
    # La escala de la interfaz viaja como variable de entorno del servicio.
    # El arranque automático sigue siendo el de siempre (env ... quickshell):
    # si este drop-in falta o el fichero no existe, systemd arranca igual con
    # escala 1, así que nunca puede dejar la shell sin arrancar.
    local dropin_dir="$CONFIG_HOME/systemd/user/caparazon-shell.service.d"
    echo "Preparando la escala de la interfaz"
    mkdir -p "$dropin_dir"
    cat > "$dropin_dir/scale.conf" <<'EOF'
[Service]
EnvironmentFile=-%h/.config/caparazon/scale.env
EOF
    systemctl --user daemon-reload 2>/dev/null || true
}

install_autostart() {
    echo "Registrando el arranque automatico"
    mkdir -p "$AUTOSTART_DIR"
    # El arranque llama a este lanzador: sin permiso de ejecución systemd
    # falla con 203/EXEC y la shell no arranca (pasa si el repo se copió
    # desde un zip o un montaje que pierde los permisos).
    if [ -f "$SHELL_DIR/scripts/caparazon-shell" ]; then
        chmod 755 "$SHELL_DIR/scripts/caparazon-shell"
    fi
    if [ ! -x "$SHELL_DIR/scripts/caparazon-shell" ]; then
        echo "AVISO: falta $SHELL_DIR/scripts/caparazon-shell o no es ejecutable" >&2
    fi
    sed -e "s|@HOME@|$HOME|g" \
        "$REPO/integration/autostart/ezku-desktops-bridge.desktop.in" \
        > "$AUTOSTART_DIR/ezku-desktops-bridge.desktop"
    sed -e "s|@HOME@|$HOME|g" \
        "$REPO/integration/autostart/caparazon-guardian.desktop.in" \
        > "$AUTOSTART_DIR/caparazon-guardian.desktop"
}

stop_stale_app_units() {
    # systemd convierte cada .desktop de autostart en una unit app-*: un
    # resto del arranque antiguo (por ejemplo un .bak) abriría una segunda
    # shell junto a la del servicio.
    local unit
    while IFS= read -r unit; do
        [ -n "$unit" ] || continue
        systemctl --user disable --now "$unit" >/dev/null 2>&1 || true
    done < <(
        systemctl --user list-units --all --no-legend --plain 'app-caparazon*' \
            2>/dev/null | cut -d' ' -f1
    )
}

install_shell_service() {
    local shell_path="$1"
    echo "Instalando el servicio de la shell"
    local unit_dir="$CONFIG_HOME/systemd/user"
    local unit_path="$unit_dir/caparazon-shell.service"
    mkdir -p "$unit_dir"
    sed -e "s|@SHELL_LAUNCHER@|$shell_path/scripts/caparazon-shell|g" \
        -e "s|@BIN_DIR@|$BIN_DIR|g" \
        "$REPO/integration/systemd/caparazon-shell.service.in" \
        > "$unit_path"
    chmod 644 "$unit_path"
    # Si el lanzador no está, el servicio no puede arrancar: se avisa con
    # el remedy, no con un 203/EXEC cinco minutos después.
    if [ ! -x "$shell_path/scripts/caparazon-shell" ]; then
        echo "ERROR: falta $shell_path/scripts/caparazon-shell o no es ejecutable." >&2
        echo "       El servicio no arrancara hasta arreglarlo." >&2
        echo "       Fix: install -m755 $REPO/scripts/caparazon-shell" \
            "$shell_path/scripts/caparazon-shell" >&2
    fi
    # El arranque deja de ser un .desktop de autostart: ahora lo manda
    # systemd, que sobrevive a una actualización del repo.
    stop_stale_app_units
    rm -f "$AUTOSTART_DIR"/caparazon.desktop*
    systemctl --user daemon-reload \
        || echo "AVISO: no se pudo recargar systemd --user" >&2
    systemctl --user disable --now app-caparazon@autostart.service >/dev/null 2>&1 \
        || true
    # Si el servicio fallo muchas veces, systemd lo bloquea ("start request
    # repeated too quickly"): hay que limpiar ese estado antes de arrancarlo.
    systemctl --user reset-failed caparazon-shell.service >/dev/null 2>&1 || true
    systemctl --user enable --now caparazon-shell.service \
        || echo "AVISO: no se pudo habilitar caparazon-shell.service" >&2
}

existing_shell_dir() {
    local unit="$CONFIG_HOME/systemd/user/caparazon-shell.service"
    local autostart="$AUTOSTART_DIR/caparazon.desktop"
    local path
    if [ -f "$unit" ]; then
        path="$(sed -n 's|^ExecStart=\(.*\)/scripts/caparazon-shell$|\1|p' "$unit" | head -n 1)"
        if [ -n "$path" ] && [ -f "$path/shell.qml" ]; then
            printf '%s\n' "$path"
            return 0
        fi
    fi
    [ -f "$autostart" ] || return 1
    path="$(sed -n 's/.*quickshell -p \([^ ]*\).*/\1/p' "$autostart" | head -n 1)"
    # Arranque con el lanzador (aplica la escala): sale la ruta del script.
    if [ -z "$path" ]; then
        path="$(sed -n 's|^Exec=\(.*\)/scripts/caparazon-shell$|\1|p' "$autostart" | head -n 1)"
    fi
    [ -n "$path" ] || return 1
    [ -f "$path/shell.qml" ] || return 1
    printf '%s\n' "$path"
}

install_shortcut() {
    local shell_path="$1"
    local applications="$DATA_HOME/applications"
    local desktop="$applications/$MENU_SHORTCUT_ID.desktop"
    echo "Instalando el atajo global del menu"
    mkdir -p "$applications"
    # Ruta absoluta: el demonio de atajos puede no heredar el PATH de la
    # sesion (pasa en KDE recien instalado sobre Mint) y el Exec pelado
    # "quickshell" no resolveria al apretar Meta.
    local qs_bin
    qs_bin="$(command -v quickshell 2>/dev/null || printf 'quickshell')"
    sed -e "s|@SHELL_PATH@|$shell_path|g" \
        -e "s|^Exec=quickshell |Exec=$qs_bin |" \
        "$REPO/integration/shortcuts/caparazon-menu.desktop.in" \
        > "$desktop"
    chmod 644 "$desktop"
    # El enlace en kglobalshortcutsrc se escribe siempre, aunque la
    # instalacion corra desde Cinnamon u otra sesion: al entrar a Plasma
    # el atajo ya existe. El registro en caliente solo aplica en Plasma.
    bind_shortcut_key
    refresh_service_cache
    if ! is_kde_session; then
        echo "       OJO: esta sesion no es Plasma; Meta quedo enlazado en el"
        echo "       archivo y respondera al entrar en sesion Plasma (Wayland)."
        echo "       En niri los atajos los aporta el bloque binds de ~/.config/niri/config.kdl"
    fi
}

refresh_service_cache() {
    local builder
    for builder in kbuildsycoca6 kbuildsycoca5; do
        if command -v "$builder" >/dev/null 2>&1; then
            "$builder" --noincremental >/dev/null 2>&1 || true
            return 0
        fi
    done
}

refresh_shortcut_hint() {
    if [ "$META_SHORTCUT_VERIFIED" = "1" ]; then
        return 0
    fi
    if pgrep -x kwin_wayland >/dev/null 2>&1; then
        echo "       El atajo global se activa al reiniciar el compositor"
        echo "       (o al cerrar y abrir la sesion)."
    fi
}

bind_shortcut_key() {
    local file="$CONFIG_HOME/kglobalshortcutsrc"
    mkdir -p "$CONFIG_HOME"
    touch "$file"
    if grep -qF "$MENU_SHORTCUT_SECTION" "$file"; then
        sed -i "/$MENU_SHORTCUT_PATTERN/,/^\[/ s|^_launch=.*|_launch=$MENU_SHORTCUT_KEY|" \
            "$file"
    else
        printf '\n%s\n_launch=%s\n' "$MENU_SHORTCUT_SECTION" "$MENU_SHORTCUT_KEY" \
            >> "$file"
    fi
    free_meta_for_caparazon "$file"
    if is_kde_session; then
        apply_meta_shortcut_hot || true
    fi
    return 0
}

# Forzar Meta en caliente: escribir el archivo no basta en muchas distros,
# porque KGlobalAccel no relee kglobalshortcutsrc hasta reiniciar la sesion
# y el .desktop nuevo aun no esta en la cache de servicios. Se refresca la
# cache, se registra la accion y se asigna la tecla Super (16777250) por
# D-Bus, para que el menu responda sin cerrar sesion ni hacerlo a mano.
# Verificacion real: KGlobalAccel dice que nuestra accion tiene Meta y
# que Meta no quedo en manos de otra accion (plasmashell).
meta_shortcut_registered() {
    local action="['$MENU_SHORTCUT_ID.desktop','_launch','Caparazon Menu','']"
    local keys owner
    keys="$(gdbus call --timeout 5 --session \
        --dest org.kde.kglobalaccel --object-path /kglobalaccel \
        --method org.kde.KGlobalAccel.shortcutKeys \
        "$action" 2>/dev/null)" || return 1
    printf '%s' "$keys" | grep -q "16777250" || return 1
    owner="$(gdbus call --timeout 5 --session \
        --dest org.kde.kglobalaccel --object-path /kglobalaccel \
        --method org.kde.KGlobalAccel.action \
        16777250 2>/dev/null)" || return 1
    printf '%s' "$owner" | grep -q "$MENU_SHORTCUT_ID"
}

apply_meta_shortcut_hot() {
    if ! command -v gdbus >/dev/null 2>&1; then
        echo "       AVISO: falta gdbus (paquete libglib2.0-bin en Debian/Ubuntu/Mint,"
        echo "       glib2 en Arch/Fedora) y no se pudo registrar Meta en caliente."
        echo "       El enlace quedo en kglobalshortcutsrc: cierra sesion, entra en"
        echo "       sesion Plasma y Meta deberia abrir el menu."
        return 1
    fi
    # En KDE recien instalado el demonio puede no estar corriendo aun.
    if command -v systemctl >/dev/null 2>&1; then
        systemctl --user start plasma-kglobalaccel.service >/dev/null 2>&1 || true
    fi
    local action="['$MENU_SHORTCUT_ID.desktop','_launch','Caparazon Menu','']"
    local intento
    for intento in 1 2 3; do
        if command -v kbuildsycoca6 >/dev/null 2>&1; then
            kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
        fi
        gdbus call --timeout 5 --session \
            --dest org.kde.kglobalaccel --object-path /kglobalaccel \
            --method org.kde.KGlobalAccel.doRegister \
            "$action" >/dev/null 2>&1 || true
        gdbus call --timeout 5 --session \
            --dest org.kde.kglobalaccel --object-path /kglobalaccel \
            --method org.kde.KGlobalAccel.setShortcutKeys \
            "$action" "[([16777250,0,0,0],)]" 4 >/dev/null 2>&1 || true
        if meta_shortcut_registered; then
            META_SHORTCUT_VERIFIED=1
            echo "       Atajo Meta verificado en vivo con KGlobalAccel."
            return 0
        fi
        sleep 1
    done
    echo "       AVISO: Meta quedo enlazado en los ajustes pero KGlobalAccel no"
    echo "       confirmo el registro en caliente. Para activarlo:"
    echo "       1. Cierra sesion y entra en sesion Plasma (Wayland), no Cinnamon."
    echo "       2. Si sigue sin responder: Ajustes del sistema > Atajos >"
    echo "          Caparazon Menu debe decir Meta, y el lanzador de plasmashell"
    echo "          NO debe tener Meta (dejalo en Alt+F1); dos acciones con la"
    echo "          misma tecla hacen que no dispare ninguna."
    echo "       3. Prueba el comando: quickshell -p ${ACTIVE_SHELL_DIR:-$HOME/.config/quickshell/caparazon} ipc call menu toggle"
    return 1
}

# KGlobalAccel no dispara ninguna de las dos acciones cuando dos comparten el
# mismo atajo. plasmashell usa Meta por defecto para su lanzador, así que se
# queda solo con Alt+F1 y Meta pasa a ser exclusivo del menú de Caparazón.
free_meta_for_caparazon() {
    local file="$1"
    local line current
    line="$(grep -m1 '^activate application launcher=' "$file" 2>/dev/null || true)"
    current="${line#*=}"
    current="${current%%,*}"
    if [ -n "$current" ] && ! printf '%s' "$current" | grep -q "Meta"; then
        return 0
    fi
    if [ -n "$line" ]; then
        sed -i 's|^\(activate application launcher=\)[^,]*|\1Alt+F1|' "$file"
    fi
    # Aplicarlo en caliente evita reiniciar KWin o cerrar la sesión.
    if is_kde_session && command -v gdbus >/dev/null 2>&1; then
        gdbus call --timeout 5 --session \
            --dest org.kde.kglobalaccel --object-path /kglobalaccel \
            --method org.kde.KGlobalAccel.setShortcutKeys \
            "['plasmashell','activate application launcher','','']" \
            "[([150994992,0,0,0],)]" 4 >/dev/null 2>&1 || true
    fi
}

remove_shortcut() {
    rm -f "$DATA_HOME/applications/$MENU_SHORTCUT_ID.desktop"
    local file="$CONFIG_HOME/kglobalshortcutsrc"
    if [ ! -f "$file" ]; then
        return 0
    fi
    sed -i "/$MENU_SHORTCUT_PATTERN/,/^\[/ s|^_launch=.*|_launch=none|" "$file"
}

fetch_theme_engine() {
    echo "Obteniendo el motor accent-theme"
    if [ -d "$ACCENT_THEME_SOURCE/.git" ]; then
        git -C "$ACCENT_THEME_SOURCE" pull --ff-only
    elif [ -d "$ACCENT_THEME_SOURCE" ]; then
        echo "       usando el checkout local $ACCENT_THEME_SOURCE"
    else
        mkdir -p "$(dirname "$ACCENT_THEME_SOURCE")"
        case "$ACCENT_THEME_REPO" in
            http*) git clone --depth 1 "$ACCENT_THEME_REPO" "$ACCENT_THEME_SOURCE" ;;
            *) git clone "$ACCENT_THEME_REPO" "$ACCENT_THEME_SOURCE" ;;
        esac
    fi
}

install_theme_engine() {
    echo "Instalando el motor accent-theme"
    bash "$ACCENT_THEME_SOURCE/install.sh" instalar
}

register_caparazon_theme() {
    echo "Registrando las plantillas de Caparazon"
    "$ACCENT_THEME_BIN" register --app caparazon-shell \
        --descriptor "$ACCENT_THEME_DESCRIPTOR"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-oled \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_OLED"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-perla \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_PERLA"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-ghost \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_GHOST"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-mamba-negra \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_MAMBA_NEGRA"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-liquid-glass \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_LIQUID_GLASS"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-comic \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_COMIC"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-vidrio-mamba \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_VIDRIO_MAMBA"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-tinta-mamba \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_TINTA_MAMBA"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-cristal-anime \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_CRISTAL_ANIME"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-mamba-anime \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_MAMBA_ANIME"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-pixel \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_PIXEL"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-pixel-mamba \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_PIXEL_MAMBA"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-neon \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_NEON"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-acuarela \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_ACUARELA"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-acuarela-mamba \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_ACUARELA_MAMBA"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-crt \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_CRT"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-tela \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_TELA"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-tela-mamba \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_TELA_MAMBA"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-nebula \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_NEBULA"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-nebula-mamba \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_NEBULA_MAMBA"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-nevada \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_NEVADA"
    "$ACCENT_THEME_BIN" register --app caparazon-shell-nevada-mamba \
        --descriptor "$ACCENT_THEME_DESCRIPTOR_NEVADA_MAMBA"
    "$ACCENT_THEME_BIN" generate
}

link_xdg_cache() {
    if [ "$CACHE_HOME" = "$HOME/.cache" ]; then
        return 0
    fi
    mkdir -p "$CACHE_HOME" "$HOME/.cache/caparazon"
    if [ -L "$CACHE_HOME/caparazon" ]; then
        rm -f "$CACHE_HOME/caparazon"
    elif [ -e "$CACHE_HOME/caparazon" ]; then
        echo "AVISO: $CACHE_HOME/caparazon ya existe y no es un enlace." >&2
        echo "       Enlaza a mano si lo quieres usar: $HOME/.cache/caparazon" >&2
        return 0
    fi
    ln -s "$HOME/.cache/caparazon" "$CACHE_HOME/caparazon"
}

validate_one_palette() {
    local palette="$1"
    local missing_tokens=""
    local token
    if [ ! -f "$palette" ]; then
        echo "ERROR: el motor no genero $palette" >&2
        return 1
    fi
    while read -r token || [ -n "$token" ]; do
        [ -z "$token" ] && continue
        if ! grep -q "\"$token\"" "$palette"; then
            missing_tokens="$missing_tokens $token"
        fi
    done < "$ACCENT_THEME_TOKENS"
    if [ -n "$missing_tokens" ]; then
        echo "ERROR: la paleta $palette no contiene:$missing_tokens" >&2
        return 1
    fi
    echo "Paleta validada en $palette"
}

validate_palette() {
    local palette
    for palette in "${ACCENT_THEME_PALETTES[@]}"; do
        validate_one_palette "$palette"
    done
}

install_theme() {
    install_app_theme_assets
    if ! is_kde_session; then
        echo "El motor accent-theme es exclusivo de KDE/Plasma: se omite."
        echo "       La shell usara su paleta Material por defecto (matugen no hace falta)."
        if ! command -v powerprofilesctl >/dev/null 2>&1; then
            echo "AVISO: el selector de perfil energético necesita power-profiles-daemon."
            echo "       En PikaOS: sudo apt install power-profiles-daemon"
        fi
        if ! dpkg-query -W -f='${db:Status-Abbrev}' papirus-icon-theme 2>/dev/null \
            | grep -q '^ii'; then
            echo "AVISO: en niri la shell necesita el tema de iconos Papirus."
            echo "       En PikaOS: sudo apt install papirus-icon-theme"
        fi
        require_niri_runtime_dependencies
        return 0
    fi
    echo "Conectando el tema accent-theme"
    require_theme_dependencies
    require_kde_theme_dependencies
    fetch_theme_engine
    install_theme_engine
    register_caparazon_theme
    link_xdg_cache
    validate_palette
}

remove_caparazon_theme() {
    rm -f "$ACCENT_THEME_INSTALLED_DESCRIPTOR" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_OLED" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_PERLA" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_GHOST" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_MAMBA_NEGRA" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_LIQUID_GLASS" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_COMIC" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_VIDRIO_MAMBA" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_TINTA_MAMBA" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_CRISTAL_ANIME" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_MAMBA_ANIME" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_PIXEL" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_PIXEL_MAMBA" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_NEON" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_ACUARELA" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_ACUARELA_MAMBA" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_CRT" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_TELA" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_NEBULA" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_TELA_MAMBA"
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_NEBULA_MAMBA"
    rm -rf "$ACCENT_THEME_TEMPLATE_DIR" \
        "$ACCENT_THEME_TEMPLATE_DIR_OLED" \
        "$ACCENT_THEME_TEMPLATE_DIR_PERLA" \
        "$ACCENT_THEME_TEMPLATE_DIR_GHOST" \
        "$ACCENT_THEME_TEMPLATE_DIR_MAMBA_NEGRA" \
        "$ACCENT_THEME_TEMPLATE_DIR_LIQUID_GLASS" \
        "$ACCENT_THEME_TEMPLATE_DIR_COMIC" \
        "$ACCENT_THEME_TEMPLATE_DIR_VIDRIO_MAMBA" \
        "$ACCENT_THEME_TEMPLATE_DIR_TINTA_MAMBA" \
        "$ACCENT_THEME_TEMPLATE_DIR_CRISTAL_ANIME" \
        "$ACCENT_THEME_TEMPLATE_DIR_MAMBA_ANIME" \
        "$ACCENT_THEME_TEMPLATE_DIR_PIXEL" \
        "$ACCENT_THEME_TEMPLATE_DIR_PIXEL_MAMBA" \
        "$ACCENT_THEME_TEMPLATE_DIR_NEON" \
        "$ACCENT_THEME_TEMPLATE_DIR_ACUARELA" \
        "$ACCENT_THEME_TEMPLATE_DIR_ACUARELA_MAMBA" \
        "$ACCENT_THEME_TEMPLATE_DIR_CRT" \
        "$ACCENT_THEME_TEMPLATE_DIR_TELA" \
        "$ACCENT_THEME_TEMPLATE_DIR_NEBULA" \
        "$ACCENT_THEME_TEMPLATE_DIR_TELA_MAMBA"
        "$ACCENT_THEME_TEMPLATE_DIR_NEBULA_MAMBA"
    rm -rf "$APP_THEME_CONFIG_DIR"
    rm -f "$CONFIG_HOME/caparazon/app-theme.json"
    rm -f "${ACCENT_THEME_PALETTES[@]}"
    if [ -L "$CACHE_HOME/caparazon" ]; then
        rm -f "$CACHE_HOME/caparazon"
    fi
}


# Pantalla de bloqueo Caparazon: el greeter de Plasma 6 carga el paquete
# shell org.kde.plasma.desktop por nombre fijo, asi que se instala una
# copia local de ese paquete con nuestro LockScreen.qml dentro (la copia
# del usuario manda sobre la del sistema, sin tocar /usr). Tambien va el
# paquete look-and-feel y la configuracion del greeter. La caratula
# cover.jpg la mantiene al dia la propia shell (LockScreenSync).
install_lockscreen() {
    if ! is_kde_session; then
        return 0
    fi
    local src="$REPO/integration/lockscreen/org.caparazon.lockscreen"
    local system_shell="/usr/share/plasma/shells/org.kde.plasma.desktop"
    if [ ! -d "$src" ] || [ ! -d "$system_shell" ]; then
        echo "Sin paquete shell de Plasma: se salta la pantalla de bloqueo"
        return 0
    fi
    echo "Instalando pantalla de bloqueo Caparazon"
    local overlay="$DATA_HOME/plasma/shells/org.kde.plasma.desktop"
    mkdir -p "$(dirname "$overlay")"
    rm -rf "$overlay"
    cp -r "$system_shell" "$overlay"
    cp "$src/contents/lockscreen/LockScreen.qml" \
        "$overlay/contents/lockscreen/LockScreen.qml"
    cp "$src/contents/lockscreen/Phrases.js" \
        "$overlay/contents/lockscreen/Phrases.js"
    if [ ! -f "$overlay/contents/lockscreen/cover.jpg" ]; then
        cp "$src/contents/lockscreen/cover.jpg" \
            "$overlay/contents/lockscreen/cover.jpg"
    fi
    if [ ! -f "$overlay/contents/lockscreen/wallpaper.jpg" ]; then
        cp "$src/contents/lockscreen/wallpaper.jpg" \
            "$overlay/contents/lockscreen/wallpaper.jpg"
    fi
    local lookandfeel="$DATA_HOME/plasma/look-and-feel/org.caparazon.lockscreen"
    mkdir -p "$(dirname "$lookandfeel")"
    rm -rf "$lookandfeel"
    cp -r "$src" "$lookandfeel"
    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file kscreenlockerrc --group Greeter \
            --key Theme org.caparazon.lockscreen
        kwriteconfig6 --file kdeglobals --group KDE \
            --key LookAndFeelPackage org.caparazon.lockscreen
    fi
}

# OSD propio: la píldora de Caparazón sustituye a la de KDE. Sin apagar
# la de Plasma saldrían dos avisos a la vez con las teclas multimedia.
install_osd() {
    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file plasmarc --group OSD --key Enabled false
        echo "OSD de KDE apagado: manda el de Caparazon"
        # plasmashell puede cachear el ajuste; reiniciarlo lo aplica sin
        # esperar al siguiente inicio de sesión.
        if systemctl --user is-active plasma-plasmashell.service >/dev/null 2>&1; then
            systemctl --user try-restart plasma-plasmashell.service >/dev/null 2>&1 || true
        fi
    fi
}

remove_osd() {
    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file plasmarc --group OSD --key Enabled --delete
    fi
}

remove_lockscreen() {
    rm -rf "$DATA_HOME/plasma/shells/org.kde.plasma.desktop"
    rm -rf "$DATA_HOME/plasma/look-and-feel/org.caparazon.lockscreen"
    if command -v kwriteconfig6 >/dev/null 2>&1; then
        kwriteconfig6 --file kscreenlockerrc --group Greeter \
            --key Theme --delete 2>/dev/null || true
        local current
        current="$(kreadconfig6 --file kdeglobals --group KDE \
            --key LookAndFeelPackage 2>/dev/null || true)"
        if [ "$current" = "org.caparazon.lockscreen" ]; then
            kwriteconfig6 --file kdeglobals --group KDE \
                --key LookAndFeelPackage --delete 2>/dev/null || true
        fi
    fi
}

# Tema SDDM Caparazon: login con la cara del bloqueo y el estilo
# activo de la shell. SDDM corre como usuario sddm y no lee el home,
# asi que la shell escribe state.json/background.jpg dentro de la
# carpeta del tema; para eso se deja con grupo del usuario y g+w.
# Requiere sudo: sin el, se avisa y la instalacion sigue.
install_sddm() {
    # Plasma Login Manager (plasmalogin) es el display manager en
    # Soplos/Debian nuevo: su greeter trae el QML incrustado en el
    # binario (qrc:/qt/qml/org/kde/plasma/login/Main.qml) y hoy no
    # acepta temas look-and-feel ni lockscreen personalizados. Lo que
    # si se puede sincronizar es el fondo del greeter en
    # /etc/plasmalogin.conf [Greeter][Wallpaper]. El tema SDDM de
    # abajo queda como compatibilidad para distros con SDDM.
    if systemctl is-active --quiet plasmalogin.service 2>/dev/null; then
        echo "Plasma Login Manager detectado: su greeter no acepta temas"
        echo "personalizados todavia; se sincroniza el fondo de bloqueo."
        if sudo -n true 2>/dev/null && command -v kwriteconfig6 >/dev/null 2>&1; then
            local img
            img="$(kreadconfig6 --file kscreenlockerrc \
                --group Greeter --group Wallpaper --group org.kde.image \
                --group General --key Image 2>/dev/null || true)"
            if [ -n "$img" ]; then
                sudo kwriteconfig6 --file /etc/plasmalogin.conf \
                    --group Greeter --group Wallpaper \
                    --group org.kde.image --group General \
                    --key Image "$img"
            fi
        else
            echo "  (sin sudo no se toca /etc/plasmalogin.conf)"
        fi
        return 0
    fi
    local src="$REPO/integration/sddm/caparazon"
    if [ ! -d "$src" ] || [ ! -d /usr/share/sddm/themes ]; then
        return 0
    fi
    if ! sudo -n true 2>/dev/null; then
        echo "Tema SDDM: se salta (necesita sudo). Para instalarlo:"
        echo "  sudo cp -r $src /usr/share/sddm/themes/caparazon"
        echo "  sudo chgrp -R \"$(id -gn)\" /usr/share/sddm/themes/caparazon"
        echo "  sudo chmod -R g+w /usr/share/sddm/themes/caparazon"
        echo "  printf '[Theme]\nCurrent=caparazon\n' | sudo tee /etc/sddm.conf.d/caparazon.conf"
        return 0
    fi
    echo "Instalando tema SDDM Caparazon"
    sudo rm -rf /usr/share/sddm/themes/caparazon
    sudo cp -r "$src" /usr/share/sddm/themes/caparazon
    sudo chgrp -R "$(id -gn)" /usr/share/sddm/themes/caparazon
    sudo chmod -R g+w /usr/share/sddm/themes/caparazon
    sudo mkdir -p /etc/sddm.conf.d
    printf '[Theme]\nCurrent=caparazon\n' \
        | sudo tee /etc/sddm.conf.d/caparazon.conf >/dev/null
}

remove_sddm() {
    if ! sudo -n true 2>/dev/null; then
        if [ -d /usr/share/sddm/themes/caparazon ]; then
            echo "Tema SDDM: quitalo con sudo rm -rf /usr/share/sddm/themes/caparazon /etc/sddm.conf.d/caparazon.conf"
        fi
        return 0
    fi
    sudo rm -rf /usr/share/sddm/themes/caparazon
    sudo rm -f /etc/sddm.conf.d/caparazon.conf
}

uninstall_theme() {
    remove_caparazon_theme
    if [ ! -f "$ACCENT_THEME_SOURCE/install.sh" ]; then
        return 0
    fi
    echo "Desinstalando el motor accent-theme"
    bash "$ACCENT_THEME_SOURCE/install.sh" desinstalar
}

uninstall() {
    echo "Quitando Caparazon"
    systemctl --user disable --now caparazon-shell.service >/dev/null 2>&1 || true
    rm -f "$CONFIG_HOME/systemd/user/caparazon-shell.service"
    rm -rf "$SHELL_DIR"
    rm -f "$AUTOSTART_DIR/caparazon.desktop"
    rm -f "$AUTOSTART_DIR/ezku-desktops-bridge.desktop"
    rm -f "$AUTOSTART_DIR/caparazon-guardian.desktop"
    rm -f "$BIN_DIR/ezku-desktops-bootstrap.sh"
    rm -f "$BIN_DIR/ezku-desktops-daemon.py"
    rm -f "$BIN_DIR/caparazon-guardian.sh"
    rm -f "$BIN_DIR/caparazon-update-check.sh"
    rm -f "$BIN_DIR/caparazon-update.sh"
    rm -f "$BIN_DIR/caparazon-wm"
    rm -f "$BIN_DIR/caparazon-shell-ipc"
    rm -f "$BIN_DIR/caparazon-shell-path"
    rm -f "$BIN_DIR/niri-solo-maximize"
    rm -f "$UPDATE_CONF"
    rm -rf "$HOME/.local/share/kwin/scripts/ezkudesktops"
    remove_shortcut
    remove_lockscreen
    remove_osd
    remove_sddm
    uninstall_theme
    echo "Listo. El proceso de Quickshell sigue vivo: cierralo con"
    echo "  pkill -f 'quickshell -p $SHELL_DIR'"
    echo "El dotfile de niri no se toca: es tuyo y puedes editarlo a mano."
}

COMMAND="instalar"
ASSUME_YES="${CAPARAZON_ASSUME_YES:-0}"
for argument in "$@"; do
    case "$argument" in
        -y|--yes) ASSUME_YES=1 ;;
        instalar|desinstalar) COMMAND="$argument" ;;
        -h|--help|help) COMMAND="help" ;;
        *)
            echo "Opcion desconocida: $argument" >&2
            usage >&2
            exit 1
            ;;
    esac
done

case "$COMMAND" in
    instalar)
        require_quickshell
        require_brightness_dependencies
        require_calendar_dependencies
        EXISTING_SHELL_DIR="$(existing_shell_dir || true)"
        if [ -n "$EXISTING_SHELL_DIR" ] && [ "$EXISTING_SHELL_DIR" != "$SHELL_DIR" ]; then
            echo "Reutilizando la shell de $EXISTING_SHELL_DIR"
            echo "No se crea una copia en $SHELL_DIR"
            if [ -f "$EXISTING_SHELL_DIR/scripts/caparazon-shell" ]; then
                chmod 755 "$EXISTING_SHELL_DIR/scripts/caparazon-shell"
            else
                # El lanzador lo ejecuta systemd como ExecStart: si falta,
                # el servicio no arranca (203/EXEC).
                mkdir -p "$EXISTING_SHELL_DIR/scripts"
                install -m755 "$REPO/scripts/caparazon-shell" \
                    "$EXISTING_SHELL_DIR/scripts/caparazon-shell"
            fi
            ACTIVE_SHELL_DIR="$EXISTING_SHELL_DIR"
        else
            install_shell
            install_autostart
            ACTIVE_SHELL_DIR="$SHELL_DIR"
        fi
        install_shell_service "$ACTIVE_SHELL_DIR"
        install_scale
        install_shortcut "$ACTIVE_SHELL_DIR"
        refresh_shortcut_hint
        install_bridge
        install_niri_config
        install_niri_icon_theme
        install_updater "$ACTIVE_SHELL_DIR"
        install_lockscreen
        install_osd
        install_sddm
        install_theme
        echo
        echo "Listo. Para probarla ahora mismo:"
        echo "  quickshell -p $ACTIVE_SHELL_DIR"
        echo
        echo "En el siguiente inicio de sesion arrancara sola."
        if is_kde_session && [ "$META_SHORTCUT_VERIFIED" = "1" ]; then
            echo "Atajo global: $MENU_SHORTCUT_KEY abre el menu central (verificado)."
        elif is_kde_session; then
            echo "Atajo global: $MENU_SHORTCUT_KEY quedo enlazado pero sin verificar"
            echo "en caliente; cierra sesion y entra en Plasma para activarlo."
        else
            echo "Atajos: Mod+Space (menu central) y Mod+Shift+E (energia) en ~/.config/niri/config.kdl"
        fi
        ;;
    desinstalar)
        uninstall
        ;;
    help)
        usage
        ;;
esac

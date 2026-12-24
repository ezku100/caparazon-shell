#!/bin/bash
# Caparazón Shell — instalador de la shell de escritorio para KDE Plasma 6 y niri.
#
#   ./install.sh [-y|--yes] [instalar|desinstalar]
#                             instala la shell, el backend Go, el puente de
#                             escritorios, el arranque automatico y el tema
#                             KDE/accent-theme
#   ./install.sh desinstalar  quita lo que instalo este script
#
# Multi-distro: detecta la familia (debian/arch/fedora/opensuse/gentoo/void/
# alpine/steamos/bazzite/nixos) y resuelve dependencias con el gestor correcto
# (packaging/). En sistemas inmutables (SteamOS, Bazzite) todo el runtime va a
# $HOME. En Plasma instala el tema de KDE; en niri copia su configuración y
# usa su puente de compositor.
set -euo pipefail
source "${BASH_SOURCE[0]%/*}/distro-detect.sh"
source "${BASH_SOURCE[0]%/*}/packaging/install-deps.sh"
detect_distro || true

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"
SHELL_DIR="$CONFIG_HOME/quickshell/caparazon"
AUTOSTART_DIR="$CONFIG_HOME/autostart"
BIN_DIR="${XDG_BIN_HOME:-$DATA_HOME/../bin}"
# XDG_BIN_HOME no es estándar en todas partes: normaliza a ~/.local/bin
# salvo que exista XDG_BIN_HOME explícito.
if [ -z "${XDG_BIN_HOME:-}" ]; then
    BIN_DIR="$HOME/.local/bin"
fi
UPDATE_CONF="$CONFIG_HOME/caparazon/update.conf"
KWIN_DIR="$DATA_HOME/kwin/scripts/ezkudesktops/contents/code"
APP_THEME_SOURCE_DIR="$REPO/integration/theme/app-theme"
APP_THEME_CONFIG_DIR="$CONFIG_HOME/caparazon/app-theme"
KDE_THEME_SOURCE="$REPO/integration/kde"

ACCENT_THEME_REPO="${ACCENT_THEME_REPO:-https://github.com/ezku100/accent-theme.git}"
ACCENT_THEME_SOURCE="${ACCENT_THEME_SOURCE:-$DATA_HOME/accent-theme/source}"
ACCENT_THEME_BIN="$BIN_DIR/accent-theme"
ACCENT_THEME_DESCRIPTOR="$REPO/integration/theme/accent-theme.toml"
ACCENT_THEME_DESCRIPTOR_OLED="$REPO/integration/theme/accent-theme-oled.toml"
ACCENT_THEME_DESCRIPTOR_PERLA="$REPO/integration/theme/accent-theme-perla.toml"
ACCENT_THEME_DESCRIPTOR_GHOST="$REPO/integration/theme/accent-theme-ghost.toml"
ACCENT_THEME_DESCRIPTOR_MAMBA_NEGRA="$REPO/integration/theme/accent-theme-mamba-negra.toml"
ACCENT_THEME_TOKENS="$REPO/integration/theme/required-tokens.txt"
ACCENT_THEME_TEMPLATE_DIR="$CONFIG_HOME/accent-theme/templates/caparazon-shell"
ACCENT_THEME_TEMPLATE_DIR_OLED="$CONFIG_HOME/accent-theme/templates/caparazon-shell-oled"
ACCENT_THEME_TEMPLATE_DIR_PERLA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-perla"
ACCENT_THEME_TEMPLATE_DIR_GHOST="$CONFIG_HOME/accent-theme/templates/caparazon-shell-ghost"
ACCENT_THEME_TEMPLATE_DIR_MAMBA_NEGRA="$CONFIG_HOME/accent-theme/templates/caparazon-shell-mamba-negra"
ACCENT_THEME_INSTALLED_DESCRIPTOR="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_OLED="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-oled.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_PERLA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-perla.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_GHOST="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-ghost.toml"
ACCENT_THEME_INSTALLED_DESCRIPTOR_MAMBA_NEGRA="$CONFIG_HOME/accent-theme/templates.d/caparazon-shell-mamba-negra.toml"
ACCENT_THEME_PALETTES=(
    "${XDG_CACHE_HOME:-$HOME/.cache}/caparazon/colors.json"
    "${XDG_CACHE_HOME:-$HOME/.cache}/caparazon/colors-oled.json"
    "${XDG_CACHE_HOME:-$HOME/.cache}/caparazon/colors-perla.json"
    "${XDG_CACHE_HOME:-$HOME/.cache}/caparazon/colors-ghost.json"
    "${XDG_CACHE_HOME:-$HOME/.cache}/caparazon/colors-mamba-negra.json"
)
# Dependencias que hacen falta en cualquier compositor.
REQUIRED_THEME_DEPENDENCIES=(matugen python3 inotifywait flock git)
# kreadconfig6 viene de KDE Frameworks: solo se exige en sesiones Plasma.
KDE_ONLY_THEME_DEPENDENCIES=(kreadconfig6)
THEME_APT_PACKAGES="matugen python3 inotify-tools util-linux libkf6config-bin git"
# ID propio de Caparazón para el atajo del menú. No reutilizamos el histórico
# net.local.quickshell-2.desktop: KWin/KGlobalAccel cachea el KService de ese
# componente con el Exec antiguo hasta reiniciar la sesión.
MENU_SHORTCUT_ID="net.local.caparazon-menu"
MENU_SHORTCUT_DESKTOP_ID="${MENU_SHORTCUT_ID}.desktop"
MENU_SHORTCUT_ACTION="_launch"
MENU_SHORTCUT_FRIENDLY="Caparazón Menu"
MENU_SHORTCUT_KEY="Meta"
MENU_SHORTCUT_KEYCODE=16777250
LEGACY_SHORTCUT_ID="net.local.quickshell-2"
MENU_SHORTCUT_SECTION="[services][${MENU_SHORTCUT_DESKTOP_ID}]"
MENU_SHORTCUT_PATTERN="^\[services\]\[${MENU_SHORTCUT_ID//./\\.}\.desktop\]$"

# Presentación sobria de la salida: secciones, pasos y avisos. Los colores
# solo se activan en terminal y respetan NO_COLOR; las pruebas capturan
# stdout sin TTY y reciben texto plano.
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ] && [ "${TERM:-dumb}" != "dumb" ]; then
    C_RESET=$'\033[0m'
    C_TITLE=$'\033[1;36m'
    C_DIM=$'\033[2m'
    C_OK=$'\033[32m'
    C_WARN=$'\033[33m'
    C_ERR=$'\033[31m'
else
    C_RESET="" C_TITLE="" C_DIM="" C_OK="" C_WARN="" C_ERR=""
fi

banner() {
    printf '\n%s  Caparazón Shell%s · instalador\n' "$C_TITLE" "$C_RESET"
    printf '%s  Quickshell 0.3 / Qt 6 · KDE Plasma 6 Wayland%s\n' "$C_DIM" "$C_RESET"
}

section() {
    printf '\n%s── %s ──%s\n' "$C_TITLE" "$1" "$C_RESET"
}

info() {
    printf '  %s\n' "$*"
}

ok() {
    printf '  %s%s%s %s\n' "$C_OK" "-" "$C_RESET" "$*"
}

warn() {
    printf '%sAVISO:%s %s\n' "$C_WARN" "$C_RESET" "$*" >&2
}

fail() {
    printf '%sERROR:%s %s\n' "$C_ERR" "$C_RESET" "$*" >&2
}

usage() {
    cat <<EOF
Uso: $(basename "$0") [-y|--yes] [instalar|desinstalar]

  instalar     Compila e instala el backend Go y la shell en $SHELL_DIR,
               registra el servicio, los atajos y el tema KDE/accent-theme
               en Plasma, y la configuración de niri cuando corresponde.
  desinstalar  Quita lo que instalo este script.

Opciones:
  -y, --yes    No preguntar nada (instalacion no interactiva).
               (tambien se puede con CAPARAZON_ASSUME_YES=1)

Notas:
  Funciona en KDE Plasma 6 Wayland y en niri; necesita Go para compilar el
  backend. En sistemas inmutables el runtime de usuario vive en ~/.local.
EOF
}

# Compositor de la sesión actual: kde, niri o unknown.
current_compositor() {
    if [ -n "${CAPARAZON_COMPOSITOR:-}" ]; then
        printf '%s\n' "$CAPARAZON_COMPOSITOR"
        return 0
    fi
    case "${XDG_CURRENT_DESKTOP:-}" in
        *KDE*) printf 'kde\n'; return 0 ;;
        *niri*) printf 'niri\n'; return 0 ;;
    esac
    if pgrep -x plasmashell >/dev/null 2>&1 || pgrep -x kwin_wayland >/dev/null 2>&1; then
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
        warn "quickshell no esta en el PATH."
        case "${DISTRO_FAMILY:-unknown}" in
            debian) info "Instala: $(install_hint quickshell) (Debian Testing/Sid o repo de Dux Labs)" >&2 ;;
            arch) info "Instala: $(install_hint quickshell)" >&2 ;;
            fedora) info "Instala: $(install_hint quickshell)" >&2 ;;
            opensuse) info "Instala: $(install_hint quickshell)" >&2 ;;
            gentoo) info "Instala: $(install_hint gui-apps/quickshell)" >&2 ;;
            void) info "Instala: $(install_hint quickshell)" >&2 ;;
            alpine) info "Instala: $(install_hint quickshell)" >&2 ;;
            steamos) info "SteamOS no lo trae: el bootstrap de usuario lo deja en ~/.local/bin (ver README)." >&2 ;;
            bazzite) info "Bazzite: brew install quickshell (el bootstrap ya lo intentó)." >&2 ;;
            nixos) info "NixOS: añádelo con home-manager (quickshell) y reejecuta." >&2 ;;
            *) info "Quickshell 0.3+ se compila desde https://github.com/quickshell-mirror/quickshell" >&2 ;;
        esac
        info "Continuando con la instalación de archivos." >&2
    fi
}

# Preflight: abortar pronto si la sesión no es KDE Plasma 6 ni niri.
preflight_session() {
    local fatal=0
    local compositor
    compositor="$(current_compositor)"
    if [ "${XDG_SESSION_TYPE:-}" = "x11" ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then
        warn "sesión X11 detectada; Caparazón Shell necesita Wayland."
        info "Elige una sesión Wayland y reejecuta." >&2
        [ "${CAPARAZON_ALLOW_UNSUPPORTED:-0}" = "1" ] || fatal=1
    fi
    if [ "$compositor" != "kde" ] && [ "$compositor" != "niri" ]; then
        warn "no se detectó una sesión KDE Plasma 6 ni niri."
        info "Inicia Plasma 6 Wayland o niri, o fuerza con CAPARAZON_ALLOW_UNSUPPORTED=1." >&2
        [ "${CAPARAZON_ALLOW_UNSUPPORTED:-0}" = "1" ] || fatal=1
    fi
    if [ "${DISTRO_FAMILY:-}" = "steamos" ] && [ -z "${WAYLAND_DISPLAY:-}" ] \
        && [ "${XDG_SESSION_TYPE:-}" != "wayland" ]; then
        warn "(SteamOS) entra en Desktop Mode; en Gaming Mode no hay sesión Plasma."
    fi
    if [ "$fatal" = "1" ]; then
        fail "entorno no soportado (ver arriba). Fuerza con CAPARAZON_ALLOW_UNSUPPORTED=1 si sabes lo que haces."
        exit 1
    fi
}

require_theme_dependencies() {
    local missing=()
    local dependency
    for dependency in "${REQUIRED_THEME_DEPENDENCIES[@]}"; do
        command -v "$dependency" >/dev/null 2>&1 || missing+=("$dependency")
    done
    if [ "${#missing[@]}" -gt 0 ]; then
        local -a pkgs=()
        local cmd
        for cmd in "${missing[@]}"; do
            local pkg
            pkg="$(_pkg_for "$cmd")"
            [ -n "$pkg" ] && pkgs+=("$pkg") || pkgs+=("$cmd")
        done
        fail "faltan dependencias del tema: ${missing[*]}"
        info "Instala: $(install_hint "${pkgs[@]}")" >&2
        info "(matugen puede venir del bootstrap de usuario si no hay paquete.)" >&2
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
        local -a pkgs=()
        local cmd
        for cmd in "${missing[@]}"; do
            local pkg
            pkg="$(_pkg_for "$cmd")"
            [ -n "$pkg" ] && pkgs+=("$pkg") || pkgs+=("$cmd")
        done
        fail "faltan dependencias de KDE para el tema: ${missing[*]}"
        info "Instala: $(install_hint "${pkgs[@]}")" >&2
        exit 1
    fi
}

require_niri_runtime_dependencies() {
    if ! command -v powerprofilesctl >/dev/null 2>&1; then
        info "AVISO: el selector de perfil energético necesita power-profiles-daemon."
    fi
    if ! command -v dpkg-query >/dev/null 2>&1 \
        || ! dpkg-query -W -f='${db:Status-Abbrev}' papirus-icon-theme 2>/dev/null | grep -q '^ii'; then
        info "AVISO: en niri la shell necesita el tema de iconos Papirus."
    fi
    if ! command -v playerctl >/dev/null 2>&1; then
        info "AVISO: las teclas multimedia de niri necesitan playerctl."
    fi
    if ! command -v waywallen-layer-shell >/dev/null 2>&1; then
        info "AVISO: el fondo de niri necesita waywallen-layer-shell:"
        info "https://github.com/waywallen/waywallen-display/releases/latest"
    fi
}

install_niri_assets() {
    local shell_path="$1"
    [ -d "$REPO/integration/niri" ] || return 0
    mkdir -p "$shell_path/integration/bin"
    rm -rf "$shell_path/integration/niri"
    cp -R "$REPO/integration/niri" "$shell_path/integration/niri"
    install -m755 "$REPO/integration/bin/caparazon-wm.py" \
        "$shell_path/integration/bin/caparazon-wm.py"
}

install_niri_config() {
    local source="$REPO/integration/niri/config.kdl"
    local target="$CONFIG_HOME/niri/config.kdl"
    [ -f "$source" ] || return 0
    if [ -e "$target" ]; then
        info "El dotfile de niri ya existe en $target; no se sobreescribe."
        return 0
    fi
    if ! command -v niri >/dev/null 2>&1; then
        info "AVISO: no se detectó niri en el PATH; el dotfile queda listo."
    fi
    if ! confirm "¿Copiar el dotfile de niri a $target?"; then
        info "Se omite el dotfile de niri. Copia manual: install -Dm644 '$source' '$target'"
        return 0
    fi
    info "Instalando el dotfile de niri en $target"
    mkdir -p "$(dirname "$target")"
    install -m644 "$source" "$target"
    if [ -d "$REPO/integration/niri/config.d" ]; then
        mkdir -p "$CONFIG_HOME/niri/config.d"
        install -m644 "$REPO/integration/niri/config.d"/*.kdl "$CONFIG_HOME/niri/config.d/"
    fi
    if command -v niri >/dev/null 2>&1; then
        niri validate -c "$target" || true
    fi
}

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
    is_kde_session && return 0
    local target="$CONFIG_HOME/niri/config.kdl"
    [ -f "$target" ] || return 0
    local cli="$REPO/integration/bin/caparazon-wm.py"
    local state kde_theme chosen
    if ! state="$(python3 "$cli" icon-theme 2>/dev/null)"; then
        info "AVISO: no se pudo leer el tema de iconos de niri."
        return 0
    fi
    kde_theme=""
    if command -v kreadconfig6 >/dev/null 2>&1; then
        kde_theme="$(kreadconfig6 --file kdeglobals --group Icons --key Theme \
            2>/dev/null || true)"
    fi
    chosen="$(resolve_niri_icon_theme "$state" "$kde_theme" 2>/dev/null || true)"
    [ -n "$chosen" ] || return 0
    if python3 "$cli" icon-theme --set "$chosen" 2>/dev/null; then
        info "Tema de iconos de niri: $chosen"
    else
        info "AVISO: no se pudo aplicar el tema de iconos '$chosen'."
    fi
}

install_shell() {
    info "Copia de la shell en $SHELL_DIR"
    if [ -d "$REPO/.git" ]; then
        git -C "$REPO" pull --ff-only >/dev/null 2>&1 || warn "no se pudo actualizar el clon (¿cambios locales?); sigo con lo que hay."
    fi
    mkdir -p "$SHELL_DIR"
    cp -r "$REPO/shell.qml" "$REPO/modules" "$REPO/theme" \
        "$REPO/components" "$REPO/assets" "$REPO/scripts" "$SHELL_DIR/"
    mkdir -p "$SHELL_DIR/integration"
    rm -rf "$SHELL_DIR/integration/kde"
    cp -R "$KDE_THEME_SOURCE" "$SHELL_DIR/integration/kde"
    install_niri_assets "$SHELL_DIR"
    # Restos de versiones anteriores: los presets/escenas y el backend Python
    # se retiraron; no deben quedar copiados en la shell instalada.
    rm -f "$SHELL_DIR/scripts/presets.py" \
        "$SHELL_DIR/scripts/kde-theme-sync.py" \
        "$SHELL_DIR/scripts/kde-wallpaper-sync.py" \
        "$SHELL_DIR/scripts/wallpaper.py" \
        "$SHELL_DIR/scripts/lyrics/lyrics.py" \
        "$SHELL_DIR/modules/music/spectrumfeed.py" \
        "$SHELL_DIR/modules/notifications/state_store.py" \
        "$SHELL_DIR/modules/appmenu/clipboard-watch.py" \
        "$SHELL_DIR/modules/secondmenu/gcal.py" \
        "$SHELL_DIR/modules/secondmenu/PresetsPanel.qml"
    rm -rf "$SHELL_DIR/assets/presets"
    # El lanzador lo ejecuta systemd como ExecStart. Sin el, el servicio
    # falla con 203/EXEC, entra en bucle de reinicios y systemd lo bloquea
    # ("start of the service was attempted too often").
    chmod 755 "$SHELL_DIR/scripts/caparazon-shell" 2>/dev/null || true
    chmod 755 "$SHELL_DIR/scripts/playsound.sh" 2>/dev/null || true
    ok "Shell copiada"
}

backend_go_bin() {
    if [ -n "${GO:-}" ] && [ -x "${GO}" ]; then
        printf '%s\n' "${GO}"
        return 0
    fi
    if [ -x /tmp/opencode/go/bin/go ]; then
        printf '%s\n' /tmp/opencode/go/bin/go
        return 0
    fi
    if command -v go >/dev/null 2>&1; then
        command -v go
        return 0
    fi
    return 1
}

build_backend() {
    if [ -n "${CAPARAZON_BACKEND_BIN:-}" ] && [ -d "$CAPARAZON_BACKEND_BIN" ] \
            && [ -x "$CAPARAZON_BACKEND_BIN/caparazon-wm" ]; then
        printf '%s\n' "$CAPARAZON_BACKEND_BIN"
        return 0
    fi
    local go_bin
    if ! go_bin="$(backend_go_bin)"; then
        fail "falta Go para compilar el backend de Caparazón Shell."
        info "Instala: $(install_hint "$(_pkg_for go)")" >&2
        info "o define GO=/ruta/a/go y vuelve a ejecutar el instalador." >&2
        exit 1
    fi
    local out
    out="$(mktemp -d "${TMPDIR:-/tmp}/caparazon-backend.XXXXXX")"
    if ! GO="$go_bin" sh "$REPO/scripts/build-backend.sh" "$out" \
            >"$out/build.log" 2>&1; then
        cat "$out/build.log" >&2
        rm -rf "$out"
        fail "no se pudo compilar el backend Go (scripts/build-backend.sh)."
        exit 1
    fi
    rm -f "$out/build.log"
    printf '%s\n' "$out"
}

install_binary() {
    local source="$1" dest="$2"
    local dir tmp
    dir="$(dirname "$dest")"
    mkdir -p "$dir"
    # Copia a un temporal en el mismo directorio y renombra: nunca desaparece
    # el binario destino mientras la shell lo invoca ("Process failed to start").
    tmp="$(mktemp "$dir/.$(basename "$dest").XXXXXX")" || return 1
    if ! install -m755 "$source" "$tmp"; then
        rm -f "$tmp"
        return 1
    fi
    if ! mv -f "$tmp" "$dest"; then
        rm -f "$tmp"
        return 1
    fi
    chmod 755 "$dest" 2>/dev/null || true
}

install_bridge() {
    info "Compilando e instalando el backend Go y los comandos en $BIN_DIR"
    mkdir -p "$BIN_DIR" "$KWIN_DIR"
    local backend_tmp
    backend_tmp="$(build_backend)"
    local binary name
    for binary in "$backend_tmp"/*; do
        [ -f "$binary" ] || continue
        name="$(basename "$binary")"
        install_binary "$binary" "$BIN_DIR/$name"
    done
    if [ "${CAPARAZON_BACKEND_BIN:-}" != "$backend_tmp" ]; then
        rm -rf "$backend_tmp"
    fi
    # Restos del backend Python anterior.
    rm -f "$BIN_DIR/ezku-desktops-daemon.py" "$BIN_DIR/caparazon-wm.py"
    # Scripts de apoyo que siguen siendo shell puro.
    [ -f "$REPO/integration/bin/ezku-desktops-bootstrap.sh" ] \
        && install -m755 "$REPO/integration/bin/ezku-desktops-bootstrap.sh" "$BIN_DIR/ezku-desktops-bootstrap.sh"
    [ -f "$REPO/integration/bin/caparazon-guardian.sh" ] \
        && install -m755 "$REPO/integration/bin/caparazon-guardian.sh" "$BIN_DIR/caparazon-guardian.sh"
    [ -f "$REPO/integration/bin/caparazon-shell-ipc.sh" ] \
        && install -m755 "$REPO/integration/bin/caparazon-shell-ipc.sh" "$BIN_DIR/caparazon-shell-ipc"
    [ -f "$REPO/integration/bin/caparazon-shell-path.sh" ] \
        && install -m755 "$REPO/integration/bin/caparazon-shell-path.sh" "$BIN_DIR/caparazon-shell-path"
    [ -f "$REPO/integration/bin/niri-solo-maximize" ] \
        && install -m755 "$REPO/integration/bin/niri-solo-maximize" "$BIN_DIR/"
    install -m644 \
        "$REPO/integration/kwin/ezkudesktops/contents/code/main.js" \
        "$KWIN_DIR/main.js"
}

install_app_theme_assets() {
    mkdir -p "$APP_THEME_CONFIG_DIR/templates" "$APP_THEME_CONFIG_DIR/templates.d"
    cp -Rf "$APP_THEME_SOURCE_DIR/templates/." "$APP_THEME_CONFIG_DIR/templates/"
    cp -Rf "$APP_THEME_SOURCE_DIR/templates.d/." "$APP_THEME_CONFIG_DIR/templates.d/"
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
    info "Instalando el actualizador automático"
    mkdir -p "$BIN_DIR" "$(dirname "$UPDATE_CONF")"
    install -m755 "$REPO/integration/bin/caparazon-update-check.sh" "$BIN_DIR/"
    install -m755 "$REPO/integration/bin/caparazon-update.sh" "$BIN_DIR/"
    printf '{\n  "repo": "%s",\n  "branch": "%s",\n  "shell": "%s"\n}\n' \
        "$update_repo" "$(update_branch "$shell_path")" "$shell_path" \
        > "$UPDATE_CONF"
}

# Comandos de usuario de Caparazón Shell: caparazon-shell es el lanzador instalado
# dentro de la copia de la shell; el resto de binarios ya viven en $BIN_DIR.
install_cli_aliases() {
    local shell_path="$1"
    if [ -f "$shell_path/scripts/caparazon-shell" ]; then
        cat > "$BIN_DIR/caparazon-shell" <<EOF
#!/bin/sh
exec "$shell_path/scripts/caparazon-shell" "\$@"
EOF
        chmod 755 "$BIN_DIR/caparazon-shell"
    fi
}

install_scale() {
    # La escala de la interfaz viaja como variable de entorno del servicio.
    # El arranque automático sigue siendo el de siempre (env ... quickshell):
    # si este drop-in falta o el fichero no existe, systemd arranca igual con
    # escala 1, así que nunca puede dejar la shell sin arrancar.
    local dropin_dir="$CONFIG_HOME/systemd/user/caparazon-shell.service.d"
    info "Preparando la escala de la interfaz"
    mkdir -p "$dropin_dir"
    # Ruta de config absoluta resuelta en instalación (respeta XDG_CONFIG_HOME):
    # el drop-in histórico fija esta misma línea para compatibilidad.
    cat > "$dropin_dir/scale.conf" <<EOF
[Service]
EnvironmentFile=-%h/.config/caparazon/scale.env
EOF
    # Si XDG_CONFIG_HOME no es ~/.config, añade el drop-in con la ruta real.
    if [ "$CONFIG_HOME" != "$HOME/.config" ]; then
        cat > "$dropin_dir/scale-xdg.conf" <<EOF
[Service]
EnvironmentFile=-$CONFIG_HOME/caparazon/scale.env
EOF
    fi
    systemctl --user daemon-reload 2>/dev/null || true
}

install_autostart() {
    info "Registrando el arranque automático"
    mkdir -p "$AUTOSTART_DIR"
    # El arranque llama a este lanzador: sin permiso de ejecución systemd
    # falla con 203/EXEC y la shell no arranca (pasa si el repo se copió
    # desde un zip o un montaje que pierde los permisos).
    if [ -f "$SHELL_DIR/scripts/caparazon-shell" ]; then
        chmod 755 "$SHELL_DIR/scripts/caparazon-shell"
    fi
    if [ ! -x "$SHELL_DIR/scripts/caparazon-shell" ]; then
        warn "falta $SHELL_DIR/scripts/caparazon-shell o no es ejecutable"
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
    info "Instalando el servicio de usuario caparazon-shell.service"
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
        fail "falta $shell_path/scripts/caparazon-shell o no es ejecutable."
        info "El servicio no arrancará hasta arreglarlo. Fix:" >&2
        info "install -m755 $REPO/scripts/caparazon-shell $shell_path/scripts/caparazon-shell" >&2
    fi
    # El arranque deja de ser un .desktop de autostart: ahora lo manda
    # systemd, que sobrevive a una actualización del repo.
    stop_stale_app_units
    rm -f "$AUTOSTART_DIR"/caparazon.desktop*
    systemctl --user daemon-reload \
        || warn "no se pudo recargar systemd --user"
    systemctl --user disable --now app-caparazon@autostart.service >/dev/null 2>&1 \
        || true
    # Si el servicio fallo muchas veces, systemd lo bloquea ("start request
    # repeated too quickly"): hay que limpiar ese estado antes de arrancarlo.
    systemctl --user reset-failed caparazon-shell.service >/dev/null 2>&1 || true
    local was_active=0
    if systemctl --user is-active --quiet caparazon-shell.service 2>/dev/null; then
        was_active=1
    fi
    # Limpia enlaces viejos de default.target antes de recrear los de
    # graphical-session.target.
    systemctl --user disable caparazon-shell.service >/dev/null 2>&1 || true
    systemctl --user enable --now caparazon-shell.service \
        || warn "no se pudo habilitar caparazon-shell.service"
    # El escáner QML de Quickshell cachea la lista de tipos por carpeta; tras
    # quitar/renombrar archivos (p. ej. PresetsPanel) una caché vieja puede
    # dejar tipos nuevos como "not a type". Es caché regenerable: se limpia
    # antes de reiniciar la shell.
    rm -rf "$CACHE_HOME/quickshell/qmlcache"
    # Reinstalar con la shell ya abierta debe cargar los archivos nuevos ya:
    # enable --now no reinicia un servicio activo.
    if [ "$was_active" = "1" ]; then
        systemctl --user restart caparazon-shell.service \
            || warn "no se pudo reiniciar caparazon-shell.service"
    fi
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

# Restos de atajos de versiones antiguas: net.local.caparazon-*.desktop*
# (incluidos los que acabaron con doble .desktop), el antiguo atajo principal
# net.local.quickshell-2.desktop y sus secciones en kglobalshortcutsrc. El
# atajo nuevo (net.local.caparazon-menu.desktop) nunca se toca.
cleanup_legacy_shortcuts() {
    local applications="$DATA_HOME/applications"
    local file base shortcuts tmp
    local dir
    for dir in "$applications" "$DATA_HOME/kglobalaccel"; do
        [ -d "$dir" ] || continue
        for file in "$dir"/net.local.caparazon-*.desktop* \
                    "$dir"/net.local.quickshell-2.desktop*; do
            [ -e "$file" ] || [ -L "$file" ] || continue
            base="$(basename "$file")"
            [ "$base" = "$MENU_SHORTCUT_DESKTOP_ID" ] && continue
            rm -f "$file"
        done
    done
    shortcuts="$CONFIG_HOME/kglobalshortcutsrc"
    [ -f "$shortcuts" ] || return 0
    if ! grep -Eq '^\[(services\]\[)?net\.local\.(caparazon-|quickshell-2\.desktop)' "$shortcuts"; then
        return 0
    fi
    tmp="$(mktemp "${shortcuts}.XXXXXX" 2>/dev/null || true)"
    [ -n "$tmp" ] || return 0
    if ! NEW_SECTION="$MENU_SHORTCUT_SECTION" NEW_TOP="[${MENU_SHORTCUT_DESKTOP_ID}]" awk '
        /^\[/ {
            skip = 0
            if ($0 ~ /^\[services\]\[net\.local\.caparazon-[^]]*\]$/ \
                && $0 != ENVIRON["NEW_SECTION"]) {
                skip = 1
            } else if ($0 ~ /^\[services\]\[net\.local\.quickshell-2\.desktop[^]]*\]$/) {
                skip = 1
            } else if ($0 ~ /^\[net\.local\.caparazon-[^]]*\]$/ \
                && $0 != ENVIRON["NEW_TOP"]) {
                skip = 1
            } else if ($0 ~ /^\[net\.local\.quickshell-2\.desktop[^]]*\]$/) {
                skip = 1
            }
        }
        !skip { print }
    ' "$shortcuts" > "$tmp"; then
        rm -f "$tmp"
        return 0
    fi
    cat "$tmp" > "$shortcuts"
    rm -f "$tmp"
}

install_shortcut() {
    local applications="$DATA_HOME/applications"
    local desktop="$applications/$MENU_SHORTCUT_DESKTOP_ID"
    info "Instalando el atajo global del menú"
    mkdir -p "$applications"
    # Exec estable: el wrapper resuelve la shell viva y traduce las acciones.
    # No dependemos de la ruta de config ni del binario de Quickshell, que
    # pueden cambiar entre instalaciones o sesiones.
    sed -e "s|@BIN_DIR@|$BIN_DIR|g" \
        "$REPO/integration/shortcuts/caparazon-menu.desktop.in" \
        > "$desktop"
    chmod 644 "$desktop"
    if is_kde_session; then
        cleanup_legacy_shortcuts
        local kglobalaccel_dir="$DATA_HOME/kglobalaccel"
        mkdir -p "$kglobalaccel_dir"
        cp -f "$desktop" "$kglobalaccel_dir/$MENU_SHORTCUT_DESKTOP_ID"
        chmod 755 "$kglobalaccel_dir/$MENU_SHORTCUT_DESKTOP_ID"
        if [ "${DISTRO_FAMILY:-unknown}" = "steamos" ]; then
            install -m644 \
                "$REPO/integration/shortcuts/steamos-gaming-mode.desktop" \
                "$applications/steamos-gaming-mode.desktop"
        fi
        install_plasma_path
        bind_shortcut_key
        clear_legacy_menu_shortcut_kglobalaccel
        refresh_service_cache
        register_menu_shortcut_kglobalaccel
    else
        info "En niri los atajos los aporta ~/.config/niri/config.kdl."
    fi
}

# La sesion Plasma no suele traer ~/.local/bin en el PATH (SteamOS, Bazzite).
# Un script en plasma-workspace/env lo anade al iniciar sesion para que los
# atajos, Konsole y los menus encuentren caparazon-wm y quickshell.
install_plasma_path() {
    local env_dir="$CONFIG_HOME/plasma-workspace/env"
    local env_file="$env_dir/10-caparazon-path.sh"
    mkdir -p "$env_dir"
    cat > "$env_file" <<EOF
# Generado por el instalador de Caparazón Shell: anade $BIN_DIR al PATH de Plasma.
case ":\$PATH:" in
    *":$BIN_DIR:"*) ;;
    *) export PATH="$BIN_DIR:\$PATH" ;;
esac
EOF
}

refresh_service_cache() {
    local builder
    for builder in kbuildsycoca6 kbuildsycoca5; do
        if command -v "$builder" >/dev/null 2>&1; then
            "$builder" --noincremental >/dev/null 2>&1 || true
        fi
    done
}

refresh_shortcut_hint() {
    if pgrep -x kwin_wayland >/dev/null 2>&1; then
        info "El atajo global de KDE se registra en caliente; si no responde, reinicia la sesión."
    fi
}

# --- KGlobalAccel (D-Bus) -------------------------------------------------

kglobalaccel_call() {
    local method="$1"
    shift
    command -v gdbus >/dev/null 2>&1 || return 0
    gdbus call --session \
        --dest org.kde.kglobalaccel --object-path /kglobalaccel \
        --method "org.kde.KGlobalAccel.$method" "$@" \
        >/dev/null 2>&1 || true
}

# KGlobalAccel usa actionId de 4 strings: componente único, acción única y
# sus nombres visibles.
kglobalaccel_action_id() {
    printf '["%s","%s","%s","%s"]' "$1" "$2" "$3" "$4"
}

# Traduce una secuencia de KDE (Alt+F1, Ctrl+Space, Meta...) al entero de
# teclas combinadas de Qt que espera KGlobalAccel. Devuelve 1 si no sabe
# interpretarla para no aplicar un atajo equivocado en caliente.
shortcut_to_qt_keycode() {
    local spec="$1"
    case "${spec,,}" in
        ""|none) return 1 ;;
        meta) printf '%s' "$MENU_SHORTCUT_KEYCODE"; return 0 ;;
    esac
    local combined=0 part upper key num
    local -a parts=()
    local IFS='+'
    read -r -a parts <<< "$spec"
    [ "${#parts[@]}" -gt 0 ] || return 1
    for part in "${parts[@]}"; do
        part="${part#"${part%%[![:space:]]*}"}"
        part="${part%"${part##*[![:space:]]}"}"
        upper="${part^^}"
        [ -n "$upper" ] || return 1
        case "$upper" in
            CTRL|CONTROL) combined=$((combined | 0x04000000)) ;;
            ALT) combined=$((combined | 0x08000000)) ;;
            SHIFT) combined=$((combined | 0x02000000)) ;;
            META|SUPER|WIN) combined=$((combined | 0x10000000)) ;;
            *)
                key=0
                case "$upper" in
                    F*)
                        num="${upper#F}"
                        case "$num" in
                            ''|*[!0-9]*) return 1 ;;
                        esac
                        if [ "$num" -ge 1 ] && [ "$num" -le 24 ]; then
                            key=$((0x01000030 + num - 1))
                        else
                            return 1
                        fi
                        ;;
                    [A-Z]) key="$(printf '%d' "'$upper")" ;;
                    [0-9]) key=$((0x30 + 10#$upper)) ;;
                    SPACE) key=$((0x20)) ;;
                    TAB) key=$((0x01000001)) ;;
                    ESC|ESCAPE) key=$((0x01000000)) ;;
                    RETURN|ENTER) key=$((0x01000004)) ;;
                    BACKSPACE) key=$((0x01000003)) ;;
                    DELETE|DEL) key=$((0x01000007)) ;;
                    INSERT|INS) key=$((0x01000006)) ;;
                    HOME) key=$((0x01000010)) ;;
                    END) key=$((0x01000011)) ;;
                    PAGEUP|PAGE_UP|PGUP) key=$((0x01000016)) ;;
                    PAGEDOWN|PAGE_DOWN|PGDOWN) key=$((0x01000017)) ;;
                    LEFT) key=$((0x01000012)) ;;
                    RIGHT) key=$((0x01000013)) ;;
                    UP) key=$((0x01000014)) ;;
                    DOWN) key=$((0x01000015)) ;;
                    PRINT) key=$((0x01000009)) ;;
                    *) return 1 ;;
                esac
                combined=$((combined | key))
                ;;
        esac
    done
    [ "$combined" -ne 0 ] || return 1
    printf '%s' "$combined"
}

kglobalaccel_keys_from_shortcuts() {
    local list="$1"
    local -a tokens=()
    local token code out="" first=1
    local IFS=','
    read -r -a tokens <<< "$list"
    for token in "${tokens[@]}"; do
        token="${token#"${token%%[![:space:]]*}"}"
        token="${token%"${token##*[![:space:]]}"}"
        [ -n "$token" ] || continue
        if ! code="$(shortcut_to_qt_keycode "$token")"; then
            return 1
        fi
        if [ "$first" -eq 1 ]; then
            out="[([${code},0,0,0],)"
            first=0
        else
            out="${out},([${code},0,0,0],)"
        fi
    done
    if [ "$first" -eq 1 ]; then
        printf '[]'
    else
        printf '%s]' "$out"
    fi
}

bind_shortcut_key() {
    # El atajo global lo gestiona KGlobalAccel de Plasma.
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
}

# KGlobalAccel no dispara ninguna de las dos acciones cuando dos comparten el
# mismo atajo. plasmashell usa Meta por defecto para su lanzador, así que se
# queda con sus demás atajos activos (Alt+F1) y Meta pasa a ser exclusivo del
# menú de Caparazón Shell.
free_meta_for_caparazon() {
    local file="$1"
    local line value new_value new_line tmp changed=0
    local i ch escaped token keys_csv cleaned_raw
    local -a fields=() active_items=() filtered=()
    [ -f "$file" ] || return 0
    line="$(grep -m1 '^activate application launcher=' "$file" 2>/dev/null || true)"
    [ -n "$line" ] || return 0
    value="${line#*=}"
    # KGlobalAccel serializa cada acción como tres campos separados por comas
    # sin escapar: claves activas, claves por defecto y nombre visible. Dentro
    # de un campo las alternativas van separadas por un tabulador, que KConfig
    # guarda como la secuencia literal \t; una coma escapada (\,) pertenece al
    # campo. Sólo se quita Meta de las claves ACTIVAS: el campo de defaults se
    # conserva para que KDE muestre su valor original.
    local cur=""
    escaped=0
    for ((i = 0; i < ${#value}; i++)); do
        ch="${value:i:1}"
        if [ "$escaped" = 1 ]; then
            cur+="$ch"
            escaped=0
        elif [ "$ch" = "\\" ]; then
            cur+="$ch"
            escaped=1
        elif [ "$ch" = "," ]; then
            fields+=("$cur")
            cur=""
        else
            cur+="$ch"
        fi
    done
    fields+=("$cur")
    [ "${#fields[@]}" -ge 2 ] || return 0
    local active="${fields[0]}"
    active="${active//\\t/$'\t'}"
    local IFS=$'\t'
    read -r -a active_items <<< "$active"
    for token in "${active_items[@]}"; do
        token="${token#"${token%%[![:space:]]*}"}"
        token="${token%"${token##*[![:space:]]}"}"
        if [ "${token,,}" = "meta" ]; then
            changed=1
            continue
        fi
        [ -n "$token" ] && filtered+=("$token")
    done
    [ "$changed" = 1 ] || return 0
    if [ "${#filtered[@]}" -eq 0 ]; then
        filtered=(Alt+F1)
    fi
    keys_csv="$(IFS=','; printf '%s' "${filtered[*]}")"
    cleaned_raw="$(IFS=$'\t'; printf '%s' "${filtered[*]}")"
    cleaned_raw="${cleaned_raw//$'\t'/\\t}"
    new_value="$cleaned_raw"
    for ((i = 1; i < ${#fields[@]}; i++)); do
        new_value+=",${fields[$i]}"
    done
    new_line="${line%%=*}=${new_value}"
    tmp="$(mktemp "${file}.XXXXXX" 2>/dev/null || true)"
    if [ -n "$tmp" ]; then
        if ORIG_LINE="$line" NEW_LINE="$new_line" awk '
            BEGIN {
                orig = ENVIRON["ORIG_LINE"]
                repl = ENVIRON["NEW_LINE"]
                done = 0
            }
            !done && $0 == orig { print repl; done = 1; next }
            { print }
        ' "$file" > "$tmp"; then
            cat "$tmp" > "$file"
        fi
        rm -f "$tmp"
    fi
    # Aplicarlo en caliente evita reiniciar KWin o cerrar la sesión.
    if command -v gdbus >/dev/null 2>&1; then
        local keys action_id
        if keys="$(kglobalaccel_keys_from_shortcuts "$keys_csv")"; then
            action_id="$(kglobalaccel_action_id "plasmashell" "activate application launcher" "" "")"
            kglobalaccel_call setShortcutKeys "$action_id" "$keys" 4
        fi
    fi
}

clear_legacy_menu_shortcut_kglobalaccel() {
    command -v gdbus >/dev/null 2>&1 || return 0
    local action_id
    action_id="$(kglobalaccel_action_id \
        "${LEGACY_SHORTCUT_ID}.desktop" "$MENU_SHORTCUT_ACTION" \
        "$MENU_SHORTCUT_FRIENDLY" "$MENU_SHORTCUT_FRIENDLY")"
    kglobalaccel_call setShortcutKeys "$action_id" "[]" 4
}

register_menu_shortcut_kglobalaccel() {
    command -v gdbus >/dev/null 2>&1 || return 0
    local action_id
    action_id="$(kglobalaccel_action_id \
        "$MENU_SHORTCUT_DESKTOP_ID" "$MENU_SHORTCUT_ACTION" \
        "$MENU_SHORTCUT_FRIENDLY" "$MENU_SHORTCUT_FRIENDLY")"
    kglobalaccel_call doRegister "$action_id"
    # Flags 6 = SetPresent (2) | NoAutoloading (4). Sin SetPresent la acción
    # recién registrada guarda las teclas pero queda con isPresent=false: D-Bus
    # la lista y invokeShortcut() funciona, pero pulsar Meta no dispara nada
    # porque KGlobalAccelD descarta acciones inactivas en keyEvent().
    kglobalaccel_call setShortcutKeys "$action_id" \
        "[([${MENU_SHORTCUT_KEYCODE},0,0,0],)]" 6
}

clear_menu_shortcut_kglobalaccel() {
    command -v gdbus >/dev/null 2>&1 || return 0
    local action_id
    action_id="$(kglobalaccel_action_id \
        "$MENU_SHORTCUT_DESKTOP_ID" "$MENU_SHORTCUT_ACTION" \
        "$MENU_SHORTCUT_FRIENDLY" "$MENU_SHORTCUT_FRIENDLY")"
    kglobalaccel_call setShortcutKeys "$action_id" "[]" 4
}

remove_shortcut() {
    cleanup_legacy_shortcuts
    rm -f "$DATA_HOME/applications/$MENU_SHORTCUT_DESKTOP_ID"
    rm -f "$DATA_HOME/kglobalaccel/$MENU_SHORTCUT_DESKTOP_ID"
    rm -f "$DATA_HOME/applications/steamos-gaming-mode.desktop"
    local file="$CONFIG_HOME/kglobalshortcutsrc"
    if [ -f "$file" ]; then
        sed -i "/$MENU_SHORTCUT_PATTERN/,/^\[/ s|^_launch=.*|_launch=none|" "$file"
    fi
    clear_menu_shortcut_kglobalaccel
}

# Drop-ins de escala que instala este script. Sólo se borran los nuestros y
# el directorio si queda vacío: no se descartan drop-ins personalizados.
remove_scale_dropins() {
    local dropin_dir="$CONFIG_HOME/systemd/user/caparazon-shell.service.d"
    [ -d "$dropin_dir" ] || return 0
    rm -f "$dropin_dir/scale.conf" "$dropin_dir/scale-xdg.conf"
    rmdir "$dropin_dir" 2>/dev/null || true
}

fetch_theme_engine() {
    info "Obteniendo el motor accent-theme"
    if [ -d "$ACCENT_THEME_SOURCE/.git" ]; then
        git -C "$ACCENT_THEME_SOURCE" pull --ff-only >/dev/null 2>&1 || true
    elif [ -d "$ACCENT_THEME_SOURCE" ]; then
        info "usando el checkout local $ACCENT_THEME_SOURCE"
    else
        mkdir -p "$(dirname "$ACCENT_THEME_SOURCE")"
        case "$ACCENT_THEME_REPO" in
            http*) git clone --depth 1 "$ACCENT_THEME_REPO" "$ACCENT_THEME_SOURCE" ;;
            *) git clone "$ACCENT_THEME_REPO" "$ACCENT_THEME_SOURCE" ;;
        esac
    fi
}

install_theme_engine() {
    info "Instalando el motor accent-theme"
    bash "$ACCENT_THEME_SOURCE/install.sh" instalar
}

# El watcher de accent-theme sólo regenera cuando cambia kdeglobals. Si
# Plasma escribe el nuevo AccentColor del wallpaper antes de que arranque el
# servicio, la shell se quedaba con la paleta anterior hasta el siguiente
# cambio de fondo. Un ExecStartPre genera una vez al arrancar (sin bloquear
# el servicio si falla) y el watcher sigue atento a los cambios posteriores.
install_accent_startup_generate() {
    local dropin_dir="$CONFIG_HOME/systemd/user/accent-theme.service.d"
    mkdir -p "$dropin_dir"
    cat > "$dropin_dir/10-generate-on-start.conf" <<EOF
[Service]
ExecStartPre=-$ACCENT_THEME_BIN generate --source auto --once
EOF
    systemctl --user daemon-reload 2>/dev/null || true
    systemctl --user try-restart accent-theme.service >/dev/null 2>&1 || true
}

register_caparazon_theme() {
    info "Registrando las plantillas y paletas de Caparazón Shell"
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
        warn "$CACHE_HOME/caparazon ya existe y no es un enlace."
        info "Enlaza a mano si lo quieres usar: $HOME/.cache/caparazon" >&2
        return 0
    fi
    ln -s "$HOME/.cache/caparazon" "$CACHE_HOME/caparazon"
}

validate_one_palette() {
    local palette="$1"
    local missing_tokens=""
    local token
    if [ ! -f "$palette" ]; then
        fail "el motor no generó $palette"
        return 1
    fi
    while read -r token || [ -n "$token" ]; do
        [ -z "$token" ] && continue
        if ! grep -q "\"$token\"" "$palette"; then
            missing_tokens="$missing_tokens $token"
        fi
    done < "$ACCENT_THEME_TOKENS"
    if [ -n "$missing_tokens" ]; then
        fail "la paleta $palette no contiene:$missing_tokens"
        return 1
    fi
    info "Paleta validada: $(basename "$palette")"
}

validate_palette() {
    local palette
    for palette in "${ACCENT_THEME_PALETTES[@]}"; do
        validate_one_palette "$palette"
    done
}

install_kde_theme() {
    local shell_path="${1:-$SHELL_DIR}"
    # Copia también los recursos dentro de la shell instalada para que
    # caparazon-kde-theme pueda resincronizar la paleta más adelante.
    if [ -d "$KDE_THEME_SOURCE" ] && [ "$shell_path" != "$REPO" ] \
            && [ -w "$shell_path" ] 2>/dev/null; then
        mkdir -p "$shell_path/integration"
        rm -rf "$shell_path/integration/kde"
        cp -R "$KDE_THEME_SOURCE" "$shell_path/integration/kde"
    fi
    local theme_bin="$BIN_DIR/caparazon-kde-theme"
    if [ ! -x "$theme_bin" ] && [ -x "$REPO/backend/bin/caparazon-kde-theme" ]; then
        theme_bin="$REPO/backend/bin/caparazon-kde-theme"
    fi
    if [ -x "$theme_bin" ]; then
        if "$theme_bin" --install --sync --no-apply >/dev/null 2>&1; then
            ok "Tema global de KDE instalado (Caparazón, Caparazón Claro, Caparazón Perla)"
            info "Seleccionable en Configuracion del Sistema > Tema global > Caparazón"
        else
            warn "no se pudo instalar el tema global Caparazón de KDE"
        fi
    else
        warn "falta el binario caparazon-kde-theme; no se instaló el tema global Caparazón"
    fi
}

remove_kde_theme() {
    local theme_bin="$BIN_DIR/caparazon-kde-theme"
    if [ -x "$theme_bin" ]; then
        "$theme_bin" --uninstall >/dev/null 2>&1 || true
    fi
    rm -f "$BIN_DIR/caparazon-kde-theme"
}

install_theme() {
    install_app_theme_assets
    if ! is_kde_session; then
        info "El tema global de KDE y accent-theme se omiten fuera de Plasma."
        require_niri_runtime_dependencies
        return 0
    fi
    install_kde_theme "${ACTIVE_SHELL_DIR:-$SHELL_DIR}"
    info "Conectando el tema accent-theme"
    require_theme_dependencies
    require_kde_theme_dependencies
    fetch_theme_engine
    install_theme_engine
    rm -f "$CONFIG_HOME/accent-theme/templates.d/"*shell*.toml
    rm -rf "$CONFIG_HOME/accent-theme/templates/"*shell*
    install_accent_startup_generate
    register_caparazon_theme
    link_xdg_cache
    validate_palette
    if [ -x "$BIN_DIR/caparazon-kde-theme" ]; then
        "$BIN_DIR/caparazon-kde-theme" --sync --no-apply >/dev/null 2>&1 \
            || warn "no se pudo sincronizar la paleta con KDE y las apps"
    fi
}

remove_caparazon_theme() {
    rm -f "$ACCENT_THEME_INSTALLED_DESCRIPTOR" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_OLED" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_PERLA" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_GHOST" \
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_MAMBA_NEGRA"
    rm -rf "$ACCENT_THEME_TEMPLATE_DIR" \
        "$ACCENT_THEME_TEMPLATE_DIR_OLED" \
        "$ACCENT_THEME_TEMPLATE_DIR_PERLA" \
        "$ACCENT_THEME_TEMPLATE_DIR_GHOST" \
        "$ACCENT_THEME_TEMPLATE_DIR_MAMBA_NEGRA"
    rm -rf "$APP_THEME_CONFIG_DIR"
    rm -f "$CONFIG_HOME/caparazon/app-theme.json"
    remove_kde_theme
    rm -f "$CONFIG_HOME/systemd/user/accent-theme.service.d/10-generate-on-start.conf"
    rmdir "$CONFIG_HOME/systemd/user/accent-theme.service.d" 2>/dev/null || true
    rm -f "${ACCENT_THEME_PALETTES[@]}"
    if [ -L "$CACHE_HOME/caparazon" ]; then
        rm -f "$CACHE_HOME/caparazon"
    fi
}

uninstall_theme() {
    remove_caparazon_theme
    if [ ! -f "$ACCENT_THEME_SOURCE/install.sh" ]; then
        return 0
    fi
    info "Desinstalando el motor accent-theme"
    bash "$ACCENT_THEME_SOURCE/install.sh" desinstalar
}

uninstall() {
    banner
    section "Desinstalando Caparazón Shell"
    systemctl --user disable --now caparazon-shell.service >/dev/null 2>&1 || true
    rm -f "$CONFIG_HOME/systemd/user/caparazon-shell.service"
    remove_scale_dropins
    rm -rf "$SHELL_DIR"
    rm -f "$AUTOSTART_DIR/caparazon.desktop"
    rm -f "$AUTOSTART_DIR/ezku-desktops-bridge.desktop"
    rm -f "$AUTOSTART_DIR/caparazon-guardian.desktop"
    rm -f "$BIN_DIR/ezku-desktops-bootstrap.sh"
    rm -f "$BIN_DIR/ezku-desktops-daemon" "$BIN_DIR/ezku-desktops-daemon.py"
    rm -f "$BIN_DIR/caparazon-guardian.sh"
    rm -f "$BIN_DIR/caparazon-update-check.sh"
    rm -f "$BIN_DIR/caparazon-update.sh"
    rm -f "$BIN_DIR/caparazon-wm" "$BIN_DIR/caparazon-shell" \
        "$BIN_DIR/caparazon-shell-ipc" "$BIN_DIR/caparazon-shell-path"
    rm -f "$BIN_DIR/caparazon" "$BIN_DIR/caparazon-cli" \
        "$BIN_DIR/caparazon-wallpaper" "$BIN_DIR/caparazon-kde-wallpaper" \
        "$BIN_DIR/caparazon-kde-theme" "$BIN_DIR/caparazon-deps" \
        "$BIN_DIR/caparazon-spectrumfeed" "$BIN_DIR/caparazon-state" \
        "$BIN_DIR/caparazon-clipboard" "$BIN_DIR/caparazon-gcal" \
        "$BIN_DIR/caparazon-lyrics"
    rm -f "$CONFIG_HOME/systemd/user/caparazon-shell.service"
    rm -f "$BIN_DIR/niri-solo-maximize"
    rm -f "$UPDATE_CONF"
    rm -rf "$DATA_HOME/kwin/scripts/ezkudesktops"
    rm -f "$CONFIG_HOME/plasma-workspace/env/10-caparazon-path.sh"
    remove_shortcut
    uninstall_theme
    section "Resumen"
    ok "Caparazón Shell, servicio, atajos y tema retirados"
    info "Tu configuración de Caparazón Shell se conserva."
    info "Si Quickshell sigue vivo: pkill -f 'quickshell -p $SHELL_DIR'"
}

COMMAND="instalar"
ASSUME_YES="${CAPARAZON_ASSUME_YES:-0}"
for argument in "$@"; do
    case "$argument" in
        -y|--yes) ASSUME_YES=1 ;;
        instalar|desinstalar) COMMAND="$argument" ;;
        -h|--help|help) COMMAND="help" ;;
        *)
            fail "opción desconocida: $argument"
            usage >&2
            exit 1
            ;;
    esac
done

case "$COMMAND" in
    instalar)
        banner
        section "Comprobando entorno"
        preflight_session
        ensure_dependencies
        require_quickshell

        section "Instalando shell"
        EXISTING_SHELL_DIR="$(existing_shell_dir || true)"
        if [ -n "$EXISTING_SHELL_DIR" ] && [ "$EXISTING_SHELL_DIR" != "$SHELL_DIR" ]; then
            info "Reutilizando la shell existente en $EXISTING_SHELL_DIR"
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
            install_niri_assets "$ACTIVE_SHELL_DIR"
        else
            install_shell
            ACTIVE_SHELL_DIR="$SHELL_DIR"
        fi

        # Orden seguro: primero archivos, puente y tema; el servicio arranca
        # al final. Si el tema falla, no queda una shell a medias arrancada.
        section "Integración y arranque"
        install_bridge "$ACTIVE_SHELL_DIR"
        install_autostart
        install_updater "$ACTIVE_SHELL_DIR"
        install_niri_config
        install_niri_icon_theme

        section "Tema y apariencia"
        install_theme

        section "Servicio y atajos"
        install_shell_service "$ACTIVE_SHELL_DIR"
        install_cli_aliases "$ACTIVE_SHELL_DIR"
        install_scale
        install_shortcut "$ACTIVE_SHELL_DIR"
        refresh_shortcut_hint

        section "Resumen"
        ok "Shell instalada en $ACTIVE_SHELL_DIR"
        ok "Binarios Go en $BIN_DIR (caparazon-wm, caparazon, caparazon-kde-theme, caparazon-wallpaper…)"
        ok "Servicio de usuario caparazon-shell.service activado al iniciar sesión"
        if is_kde_session; then
            ok "Tema global de KDE y paletas accent-theme (5 estilos)"
            info "Atajo global: $MENU_SHORTCUT_KEY abre el menú central"
        else
            info "Atajos de niri: Mod+Space (menú) y Mod+Shift+E (energía) en ~/.config/niri/config.kdl"
        fi
        printf '\n  Próximos pasos:\n'
        info "1. Probar ahora: quickshell -p $ACTIVE_SHELL_DIR"
        info "2. Reinicia la sesión para aplicar el servicio"
        ;;
    desinstalar)
        uninstall
        ;;
    help)
        usage
        ;;
esac

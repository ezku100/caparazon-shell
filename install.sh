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
    "$HOME/.cache/caparazon/colors.json"
    "$HOME/.cache/caparazon/colors-oled.json"
    "$HOME/.cache/caparazon/colors-perla.json"
    "$HOME/.cache/caparazon/colors-ghost.json"
    "$HOME/.cache/caparazon/colors-mamba-negra.json"
)
OS_RELEASE="${CAPARAZON_OS_RELEASE:-/etc/os-release}"
# Dependencias que hacen falta en cualquier compositor.
REQUIRED_THEME_DEPENDENCIES=(matugen python3 inotifywait flock git)
# kreadconfig6 viene de KDE Frameworks: solo se exige en sesiones Plasma.
KDE_ONLY_THEME_DEPENDENCIES=(kreadconfig6)
THEME_APT_PACKAGES="matugen python3 inotify-tools util-linux libkf6config-bin git"
THEME_PACMAN_PACKAGES="matugen python inotify-tools util-linux kconfig git"
CALENDAR_APT_PACKAGES="python3 python3-dateutil"
CALENDAR_PACMAN_PACKAGES="python python-dateutil"
WAYWALLEN_LAYER_SHELL_RELEASES="https://github.com/waywallen/waywallen-display/releases/latest"
MENU_SHORTCUT_ID="net.local.quickshell-2"
MENU_SHORTCUT_KEY="Meta"
MENU_SHORTCUT_SECTION="[services][${MENU_SHORTCUT_ID}.desktop]"
MENU_SHORTCUT_PATTERN="^\[services\]\[${MENU_SHORTCUT_ID//./\\.}\.desktop\]$"
# Atajo que tenia el lanzador de Plasma antes de cederle Meta a Caparazon.
PLASMA_LAUNCHER_BACKUP="$CONFIG_HOME/caparazon/plasma-launcher-shortcut"
# Lo escribe caparazon-plasma-panels: si existe, ya se decidio que hacer.
PLASMA_PANELS_STATE="$CONFIG_HOME/caparazon/plasma-panels/estado"

usage() {
    cat <<EOF
Uso: $(basename "$0") [-y|--yes] [instalar|desinstalar]

  instalar     Copia la shell a $SHELL_DIR, instala el puente de
               escritorios, registra el arranque automatico y conecta el
               tema accent-theme con la paleta dinamica.
  desinstalar  Quita lo que instalo este script.

Opciones:
  -y, --yes    No preguntar nada: acepta copiar el dotfile de niri y
               ocultar las barras de Plasma.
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

is_arch_family() {
    # Subshell: os-release define variables sueltas (NAME, VERSION...).
    [ -r "$OS_RELEASE" ] && (
        ID=""; ID_LIKE=""
        # shellcheck disable=SC1090
        . "$OS_RELEASE"
        case " $ID $ID_LIKE " in
            *" arch "*) exit 0 ;;
            *) exit 1 ;;
        esac
    )
}

# Orden para instalar paquetes en esta distro. $1: nombres en Debian;
# $2: nombres en Arch (si se omite, son los mismos).
install_hint() {
    if is_arch_family; then
        # -Syu y no -S: con la base de datos vieja pacman pide versiones que
        # ya no estan en el servidor (404), y -Sy a secas deja el sistema a
        # medio actualizar.
        printf 'En Arch/CachyOS: sudo pacman -Syu --needed %s\n' "${2:-$1}"
    else
        printf 'En PikaOS: sudo apt install %s\n' "$1"
    fi
}

require_quickshell() {
    if ! command -v quickshell >/dev/null 2>&1; then
        echo "AVISO: quickshell no esta en el PATH." >&2
        echo "       $(install_hint quickshell)" >&2
        echo "       Continuando con la instalacion de archivos." >&2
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
        echo "       $(install_hint "$THEME_APT_PACKAGES" "$THEME_PACMAN_PACKAGES")" >&2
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
        echo "       $(install_hint "$THEME_APT_PACKAGES" "$THEME_PACMAN_PACKAGES")" >&2
        exit 1
    fi
}

require_calendar_dependencies() {
    if ! python3 -c "import dateutil" >/dev/null 2>&1; then
        echo "ERROR: falta python3-dateutil para el calendario de Google." >&2
        echo "       $(install_hint "$CALENDAR_APT_PACKAGES" "$CALENDAR_PACMAN_PACKAGES")" >&2
        exit 1
    fi
}

# Dependencias que sólo usa la sesión niri. No son bloqueantes: sin ellas la
# shell arranca, pero se pierden las teclas multimedia y el fondo de Waywallen.
require_niri_runtime_dependencies() {
    if ! command -v playerctl >/dev/null 2>&1; then
        echo "AVISO: las teclas multimedia de niri necesitan playerctl."
        echo "       $(install_hint playerctl)"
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
    # shell.qml lo ejecuta por ruta relativa para los sonidos de eventos.
    install -m755 "$REPO/scripts/playsound.sh" "$SHELL_DIR/scripts/playsound.sh"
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
    install -m755 "$REPO/integration/bin/caparazon-plasma-panels.py" "$BIN_DIR/caparazon-plasma-panels"
    install -m755 "$REPO/integration/bin/niri-solo-maximize" "$BIN_DIR/"
    install -m644 \
        "$REPO/integration/kwin/ezkudesktops/contents/code/main.js" \
        "$KWIN_DIR/main.js"
}

# Con las barras de Plasma a la vista hay dos por borde, y plasmashell se
# queda con las notificaciones. Se pregunta una sola vez: una actualizacion no
# vuelve a ocultar lo que el usuario decidio mostrar.
hide_plasma_panels() {
    if ! is_kde_session || [ -e "$PLASMA_PANELS_STATE" ]; then
        return 0
    fi
    if ! command -v quickshell >/dev/null 2>&1; then
        echo "       Sin quickshell no se ocultan las barras de Plasma."
        return 0
    fi
    # Sin terminal (el boton Actualizar) nadie puede contestar: no se tocan.
    if [ "${ASSUME_YES:-0}" != "1" ] && [ ! -t 0 ]; then
        echo "       Para ocultar las barras de Plasma:"
        echo "       $BIN_DIR/caparazon-plasma-panels ocultar"
        return 0
    fi
    if ! confirm "Ocultar las barras de Plasma? (se guardan y vuelven al desinstalar)"; then
        mkdir -p "$(dirname "$PLASMA_PANELS_STATE")"
        printf 'visibles\n' > "$PLASMA_PANELS_STATE"
        echo "       Para ocultarlas mas tarde: $BIN_DIR/caparazon-plasma-panels ocultar"
        return 0
    fi
    "$BIN_DIR/caparazon-plasma-panels" ocultar || true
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
        # El guardian tambien es app-caparazon...: ese debe seguir vivo.
        systemctl --user list-units --all --no-legend --plain 'app-caparazon*' \
            2>/dev/null | cut -d' ' -f1 | grep -v guardian || true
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
    # `enable` no borra el enlace de default.target que dejo una version
    # anterior: sin esto la shell seguiria arrancando antes que Plasma.
    systemctl --user disable caparazon-shell.service >/dev/null 2>&1 || true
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
    sed -e "s|@SHELL_PATH@|$shell_path|g" \
        "$REPO/integration/shortcuts/caparazon-menu.desktop.in" \
        > "$desktop"
    chmod 644 "$desktop"
    if is_kde_session; then
        bind_shortcut_key
        refresh_service_cache
        activate_menu_shortcut
    else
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

kglobalaccel() {
    local method="$1"
    shift
    gdbus call --session \
        --dest org.kde.kglobalaccel --object-path /kglobalaccel \
        --method "org.kde.KGlobalAccel.$method" "$@" 2>/dev/null
}

# KWin solo lee kglobalshortcutsrc al arrancar. Registrar el .desktop por
# D-Bus, como hace Preferencias del sistema, activa Meta al instante. Va
# despues de refresh_service_cache: kglobalaccel busca ahi el .desktop.
activate_menu_shortcut() {
    local id="$MENU_SHORTCUT_ID.desktop"
    if command -v gdbus >/dev/null 2>&1; then
        kglobalaccel doRegister "['$id','','Caparazon Menu','']" >/dev/null || true
        kglobalaccel unRegister "['$id','','Caparazon Menu','']" >/dev/null || true
        kglobalaccel setForeignShortcutKeys \
            "['$id','_launch','Caparazon Menu','Caparazon Menu']" \
            "[([16777250,0,0,0],)]" >/dev/null || true
        if kglobalaccel actionList "([16777250,0,0,0],)" | grep -qF "$id"; then
            echo "       $MENU_SHORTCUT_KEY ya abre el menu, sin reiniciar la sesion."
            return 0
        fi
    fi
    echo "       El atajo global se activa al reiniciar el compositor"
    echo "       (o al cerrar y abrir la sesion)."
}

bind_shortcut_key() {
    # El atajo global de KDE solo aplica a Plasma; en niri manda el binds.
    if ! is_kde_session; then
        return 0
    fi
    local file="$CONFIG_HOME/kglobalshortcutsrc"
    mkdir -p "$CONFIG_HOME"
    touch "$file"
    local had_menu=0
    if grep -qF "$MENU_SHORTCUT_SECTION" "$file"; then
        had_menu=1
        sed -i "/$MENU_SHORTCUT_PATTERN/,/^\[/ s|^_launch=.*|_launch=$MENU_SHORTCUT_KEY|" \
            "$file"
    else
        printf '\n%s\n_launch=%s\n' "$MENU_SHORTCUT_SECTION" "$MENU_SHORTCUT_KEY" \
            >> "$file"
    fi
    free_meta_for_caparazon "$file" "$had_menu"
}

# KGlobalAccel no dispara ninguna de las dos acciones cuando dos comparten el
# mismo atajo. plasmashell usa Meta por defecto para su lanzador, así que se
# queda solo con Alt+F1 y Meta pasa a ser exclusivo del menú de Caparazón.
free_meta_for_caparazon() {
    local file="$1"
    local had_menu="$2"
    local line current
    line="$(grep -m1 '^activate application launcher=' "$file" 2>/dev/null || true)"
    current="${line#*=}"
    current="${current%%,*}"
    if [ -n "$current" ] && ! printf '%s' "$current" | grep -q "Meta"; then
        if [ ! -e "$PLASMA_LAUNCHER_BACKUP" ]; then
            # Una version anterior ya le habia quitado Meta sin guardar copia.
            if [ "$had_menu" = "1" ] && [ "$current" = "Alt+F1" ]; then
                current='Meta\tAlt+F1'
            fi
            mkdir -p "$(dirname "$PLASMA_LAUNCHER_BACKUP")"
            printf '%s\n' "$current" > "$PLASMA_LAUNCHER_BACKUP"
        fi
        return 0
    fi
    # Se guarda para devolverlo al desinstalar. Sin linea manda el valor de
    # fabrica de Plasma, Meta y Alt+F1.
    mkdir -p "$(dirname "$PLASMA_LAUNCHER_BACKUP")"
    printf '%s\n' "${current:-Meta\tAlt+F1}" > "$PLASMA_LAUNCHER_BACKUP"
    if [ -n "$line" ]; then
        sed -i 's|^\(activate application launcher=\)[^,]*|\1Alt+F1|' "$file"
    fi
    # Aplicarlo en caliente evita reiniciar KWin o cerrar la sesión. Antes se
    # guardan los codigos de tecla actuales, para devolver los mismos.
    if command -v gdbus >/dev/null 2>&1; then
        kglobalaccel shortcutKeys \
            "['plasmashell','activate application launcher','','']" \
            | sed -n 's/^(\(\[.*\]\),)$/\1/p' > "$PLASMA_LAUNCHER_BACKUP.keys" || true
        kglobalaccel setShortcutKeys \
            "['plasmashell','activate application launcher','','']" \
            "[([150994992,0,0,0],)]" 4 >/dev/null || true
    fi
}

remove_shortcut() {
    rm -f "$DATA_HOME/applications/$MENU_SHORTCUT_ID.desktop"
    local file="$CONFIG_HOME/kglobalshortcutsrc"
    if [ ! -f "$file" ]; then
        return 0
    fi
    sed -i "/$MENU_SHORTCUT_PATTERN/,/^\[/ s|^_launch=.*|_launch=none|" "$file"
    if command -v gdbus >/dev/null 2>&1; then
        kglobalaccel setForeignShortcutKeys \
            "['$MENU_SHORTCUT_ID.desktop','_launch','Caparazon Menu','Caparazon Menu']" \
            "@a(ai) []" >/dev/null || true
    fi
    restore_plasma_launcher "$file"
}

# Devuelve a Plasma el atajo que free_meta_for_caparazon le quito.
restore_plasma_launcher() {
    local file="$1"
    local previous escaped keys=""
    [ -f "$PLASMA_LAUNCHER_BACKUP" ] || return 0
    previous="$(cat "$PLASMA_LAUNCHER_BACKUP")"
    keys="$(cat "$PLASMA_LAUNCHER_BACKUP.keys" 2>/dev/null || true)"
    rm -f "$PLASMA_LAUNCHER_BACKUP" "$PLASMA_LAUNCHER_BACKUP.keys"
    # El archivo separa los atajos con \t literal: sed no debe interpretarlo.
    escaped="$(printf '%s' "$previous" | sed 's/[\\&|]/\\&/g')"
    sed -i "s|^\(activate application launcher=\)[^,]*|\1$escaped|" "$file"
    # En caliente. Sin codigos guardados solo se conocen los de fabrica.
    if [ -z "$keys" ]; then
        case "$previous" in
            'Meta') keys="[([16777250,0,0,0],)]" ;;
            'Meta\tAlt+F1') keys="[([16777250,0,0,0],),([150994992,0,0,0],)]" ;;
        esac
    fi
    if [ -n "$keys" ] && command -v gdbus >/dev/null 2>&1; then
        kglobalaccel setShortcutKeys \
            "['plasmashell','activate application launcher','','']" \
            "$keys" 4 >/dev/null || true
    fi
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

# Mira las carpetas de iconos, no el gestor de paquetes: vale en toda distro.
icon_theme_present() {
    local base
    for base in "$DATA_HOME/icons" "$HOME/.icons" \
        /usr/local/share/icons /usr/share/icons; do
        [ -f "$base/$1/index.theme" ] && return 0
    done
    return 1
}

install_theme() {
    install_app_theme_assets
    if ! is_kde_session; then
        echo "El motor accent-theme es exclusivo de KDE/Plasma: se omite."
        echo "       La shell usara su paleta Material por defecto (matugen no hace falta)."
        if ! command -v powerprofilesctl >/dev/null 2>&1; then
            echo "AVISO: el selector de perfil energético necesita power-profiles-daemon."
            echo "       $(install_hint power-profiles-daemon)"
        fi
        if ! icon_theme_present Papirus; then
            echo "AVISO: en niri la shell necesita el tema de iconos Papirus."
            echo "       $(install_hint papirus-icon-theme)"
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
        "$ACCENT_THEME_INSTALLED_DESCRIPTOR_MAMBA_NEGRA"
    rm -rf "$ACCENT_THEME_TEMPLATE_DIR" \
        "$ACCENT_THEME_TEMPLATE_DIR_OLED" \
        "$ACCENT_THEME_TEMPLATE_DIR_PERLA" \
        "$ACCENT_THEME_TEMPLATE_DIR_GHOST" \
        "$ACCENT_THEME_TEMPLATE_DIR_MAMBA_NEGRA"
    rm -rf "$APP_THEME_CONFIG_DIR"
    rm -f "$CONFIG_HOME/caparazon/app-theme.json"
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
    echo "Desinstalando el motor accent-theme"
    bash "$ACCENT_THEME_SOURCE/install.sh" desinstalar
}

uninstall() {
    echo "Quitando Caparazon"
    systemctl --user stop 'app-caparazon\x2dguardian@autostart.service' \
        >/dev/null 2>&1 || true
    systemctl --user disable --now caparazon-shell.service >/dev/null 2>&1 || true
    # Con la shell ya parada: Plasma pide las notificaciones solo al arrancar.
    if [ -x "$BIN_DIR/caparazon-plasma-panels" ]; then
        "$BIN_DIR/caparazon-plasma-panels" mostrar || true
    fi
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
    # Si las barras no pudieron volver, se dejan la copia y la orden.
    if ! grep -qx ocultas "$PLASMA_PANELS_STATE" 2>/dev/null; then
        rm -f "$BIN_DIR/caparazon-plasma-panels"
        rm -f "$PLASMA_PANELS_STATE"
    else
        echo "AVISO: las barras de Plasma siguen guardadas. En una sesion de Plasma:"
        echo "       $BIN_DIR/caparazon-plasma-panels mostrar"
    fi
    rm -f "$BIN_DIR/niri-solo-maximize"
    rm -f "$UPDATE_CONF"
    rm -rf "$HOME/.local/share/kwin/scripts/ezkudesktops"
    remove_shortcut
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
        require_calendar_dependencies
        EXISTING_SHELL_DIR="$(existing_shell_dir || true)"
        # Antes de escribir nada: si falta algo no queda media instalacion.
        # Con la shell ya puesta se comprueba al llegar al tema: una
        # actualizacion tiene que copiar la version nueva de todos modos.
        if [ -z "$EXISTING_SHELL_DIR" ] && is_kde_session; then
            require_theme_dependencies
            require_kde_theme_dependencies
        fi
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
        install_scale
        install_bridge
        install_niri_config
        install_niri_icon_theme
        install_updater "$ACTIVE_SHELL_DIR"
        hide_plasma_panels
        # La shell arranca con sus ayudantes puestos (caparazon-wm dice cual es
        # el monitor principal) y con las notificaciones ya libres.
        install_shell_service "$ACTIVE_SHELL_DIR"
        install_shortcut "$ACTIVE_SHELL_DIR"
        install_theme
        echo
        echo "Listo. Para probarla ahora mismo:"
        echo "  quickshell -p $ACTIVE_SHELL_DIR"
        echo
        echo "En el siguiente inicio de sesion arrancara sola."
        if is_kde_session; then
            echo "Atajo global: $MENU_SHORTCUT_KEY abre el menu central."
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

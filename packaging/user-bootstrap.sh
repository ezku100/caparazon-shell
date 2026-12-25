#!/usr/bin/env bash
# Bootstrap de Caparazón Shell en espacio de usuario — para sistemas
# inmutables (SteamOS, Bazzite/Fedora Atomic, NixOS) o sin paquete del
# gestor para quickshell/matugen. Todo el runtime queda en $HOME, que
# persiste tras actualizar el sistema:
#
#   quickshell  -> ~/.local/bin/quickshell        (compilado o brew)
#   matugen     -> ~/.local/bin/matugen           (tarball oficial o brew)
#   módulos QML -> ~/.local/lib/qt6/qml/          (solo si faltan del sistema)
#
# Nunca desactiva steamos-readonly ni ejecuta pacman/dnf sobre /usr.
# En Bazzite usa primero Homebrew (preinstalado en /home/linuxbrew);
# en SteamOS instala Homebrew en ~/.linuxbrew si no está; como último
# recurso compila Quickshell con cmake a ~/.local.
#
# Variables:
#   CAPARAZON_USER_BOOTSTRAP=0    desactiva este bootstrap (solo avisa)
#   CAPARAZON_QUICKSHELL_REF=v0.3.2 rama/tag de Quickshell a compilar
#   CAPARAZON_MATUGEN_VERSION=    versión de matugen (vacío = latest)
set -u

# Instalador de cava real en usuario (usado por el runtime de SteamOS y
# disponible como fallback de compilacion si el paquete no se pudo extraer).
# shellcheck source=/dev/null
source "${BASH_SOURCE[0]%/*}/user-cava.sh" 2>/dev/null || true
# Runtime de SteamOS (paquetes del propio repo extraidos en ~/.local).
# shellcheck source=/dev/null
source "${BASH_SOURCE[0]%/*}/steamos-runtime.sh" 2>/dev/null || true

USER_BIN="${HOME}/.local/bin"
USER_LIB="${HOME}/.local/lib"
USER_SRC_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/caparazon-build"
USER_QML_DIR="${USER_LIB}/qt6/qml"
QUICKSHELL_REPO="https://github.com/quickshell-mirror/quickshell"
QUICKSHELL_REF="${CAPARAZON_QUICKSHELL_REF:-v0.3.2}"
MATUGEN_REPO="InioX/matugen"
MATUGEN_VERSION="${CAPARAZON_MATUGEN_VERSION:-}"

user_log() { printf '[caparazon/user] %s\n' "$*"; }
user_warn() { printf '[caparazon/user] aviso: %s\n' "$*" >&2; }

# --- Homebrew ---------------------------------------------------------------
# Bazzite trae brew en /home/linuxbrew/.linuxbrew; SteamOS no trae nada y
# el sitio oficial lo instala en ~/.linuxbrew sin sudo.
brew_prefix() {
    if command -v brew >/dev/null 2>&1; then
        brew --prefix 2>/dev/null && return 0
    fi
    for prefix in /home/linuxbrew/.linuxbrew "$HOME/.linuxbrew"; do
        if [ -x "$prefix/bin/brew" ]; then
            printf '%s\n' "$prefix"
            return 0
        fi
    done
    return 1
}

ensure_brew() {
    local prefix
    prefix="$(brew_prefix || true)"
    [ -n "$prefix" ] && export PATH="$prefix/bin:$PATH" && return 0
    # SteamOS (y otros inmutables sin brew): instalación oficial en ~/.local.
    if [ "$DISTRO_FAMILY" = "steamos" ] || [ "$DISTRO_FAMILY" = "bazzite" ]; then
        user_log "instalo Homebrew en ~/.linuxbrew (sin sudo, persiste)…"
        if command -v curl >/dev/null 2>&1 && command -v bash >/dev/null 2>&1; then
            NONINTERACTIVE=1 bash -c \
                "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
                >/dev/null 2>&1 || true
            prefix="$(brew_prefix || true)"
            [ -n "$prefix" ] && export PATH="$prefix/bin:$PATH" && return 0
        fi
        user_warn "no pude instalar Homebrew; sigo con la ruta de compilación."
        return 1
    fi
    return 1
}

brew_install() {  # brew_install <formula>
    if command -v brew >/dev/null 2>&1; then
        brew install -q "$1" >/dev/null 2>&1 && return 0
        user_warn "brew install $1 falló; prueba a mano: brew install $1"
    fi
    return 1
}

# --- Quickshell -------------------------------------------------------------
user_quickshell() {
    if command -v quickshell >/dev/null 2>&1; then
        user_log "quickshell presente: $(command -v quickshell)"
        return 0
    fi
    # 1) Homebrew (Bazzite preinstalado; SteamOS tras ensure_brew).
    ensure_brew || true
    if command -v brew >/dev/null 2>&1; then
        user_log "intento «brew install quickshell»…"
        brew_install quickshell && command -v quickshell >/dev/null 2>&1 \
            && { user_log "quickshell listo vía brew."; return 0; }
    fi
    # 2) Compilación a ~/.local (SteamOS y fallback genérico).
    user_log "quickshell no está en el PATH: lo compilo en $USER_BIN (sin tocar /usr)…"
    if ! command -v git >/dev/null 2>&1; then
        user_warn "falta git para descargar Quickshell. Instálalo en modo usuario o define PATH."
        return 1
    fi
    if ! command -v cmake >/dev/null 2>&1 || ! command -v ninja >/dev/null 2>&1; then
        user_warn "faltan cmake/ninja para compilar Quickshell. En SteamOS vienen con el"
        user_warn "toolchain de desarrollo; si no están, compílalos igual que Quickshell"
        user_warn "(prefijo ~/.local) o instala un Quickshell precompilado manualmente."
        return 1
    fi
    local src="$USER_SRC_DIR/quickshell"
    mkdir -p "$USER_SRC_DIR" "$USER_BIN"
    if [ -d "$src/.git" ]; then
        git -C "$src" fetch --depth 1 origin "tag" "$QUICKSHELL_REF" >/dev/null 2>&1 \
            || git -C "$src" pull --ff-only >/dev/null 2>&1 || true
        git -C "$src" checkout -q "$QUICKSHELL_REF" 2>/dev/null || true
    else
        git clone --depth 1 --branch "$QUICKSHELL_REF" "$QUICKSHELL_REPO" "$src" \
            || { user_warn "no pude clonar Quickshell (¿sin red?). Reintenta con conexión."; return 1; }
    fi
    local build="$src/build"
    rm -rf "$build"
    cmake -S "$src" -B "$build" -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX="$HOME/.local" \
        -DCRASH_HANDLER=OFF \
        >/dev/null 2>&1 \
        || { user_warn "cmake de Quickshell falló: revisa qt6-base/qt6-declarative de desarrollo."; return 1; }
    ninja -C "$build" >/dev/null 2>&1 \
        || { user_warn "la compilación de Quickshell falló (log: ninja -C $build). Si es un ABI de Qt,"; user_warn "recompila tras la actualización del sistema: vuelve a ejecutar este instalador."; return 1; }
    cmake --install "$build" >/dev/null 2>&1 \
        || { user_warn "no pude instalar Quickshell en $HOME/.local."; return 1; }
    command -v quickshell >/dev/null 2>&1 \
        && user_log "quickshell listo: $(command -v quickshell)" \
        || { user_warn "quickshell compiló pero no está en el PATH: añade ~/.local/bin a tu PATH."; return 1; }
}

# --- matugen ----------------------------------------------------------------
user_matugen() {
    if command -v matugen >/dev/null 2>&1; then
        user_log "matugen presente: $(command -v matugen)"
        return 0
    fi
    if command -v brew >/dev/null 2>&1; then
        user_log "intento «brew install matugen»…"
        brew_install matugen && command -v matugen >/dev/null 2>&1 \
            && { user_log "matugen listo vía brew."; return 0; }
    fi
    user_log "matugen no está en el PATH: descargo el tarball oficial a $USER_BIN…"
    command -v curl >/dev/null 2>&1 || { user_warn "falta curl para descargar matugen."; return 1; }
    local arch
    arch="$(uname -m)"
    case "$arch" in
        x86_64|amd64) arch="x86_64" ;;
        aarch64|arm64) arch="aarch64" ;;
        *) user_warn "arquitectura $arch sin tarball de matugen; compílalo a mano."; return 1 ;;
    esac
    local version="$MATUGEN_VERSION" url=""
    if [ -z "$version" ]; then
        version="$(curl -fsSL "https://api.github.com/repos/$MATUGEN_REPO/releases/latest" 2>/dev/null \
            | sed -n 's/.*"tag_name": *"v\([^"]*\)".*/\1/p' | head -n1 || true)"
    fi
    [ -n "$version" ] || { user_warn "no pude saber la última versión de matugen (¿sin red?)."; return 1; }
    url="https://github.com/$MATUGEN_REPO/releases/download/v${version}/matugen-${version}-${arch}.tar.gz"
    local tmp
    tmp="$(mktemp -d)"
    if ! curl -fsSL "$url" -o "$tmp/matugen.tar.gz" 2>/dev/null; then
        user_warn "falló la descarga de matugen $version desde $url."
        rm -rf "$tmp"; return 1
    fi
    mkdir -p "$USER_BIN"
    if ! tar -xzf "$tmp/matugen.tar.gz" -C "$tmp" 2>/dev/null; then
        user_warn "el tarball de matugen no se pudo descomprimir."
        rm -rf "$tmp"; return 1
    fi
    local bin
    bin="$(find "$tmp" -maxdepth 3 -type f -name matugen | head -n1 || true)"
    if [ -z "$bin" ]; then
        user_warn "el tarball no contiene un binario «matugen» reconocible."
        rm -rf "$tmp"; return 1
    fi
    install -m755 "$bin" "$USER_BIN/matugen" || { rm -rf "$tmp"; return 1; }
    rm -rf "$tmp"
    user_log "matugen $version instalado en $USER_BIN/matugen"
}

# --- Go ----------------------------------------------------------------------
# El backend de Caparazón Shell es Go y se compila al instalar. En sistemas
# inmutables se deja una toolchain de usuario (extraída del repo en SteamOS o
# vía Homebrew en Bazzite); nunca se escribe en /usr.
user_go() {
    if command -v go >/dev/null 2>&1; then
        user_log "go presente: $(command -v go)"
        return 0
    fi
    if command -v brew >/dev/null 2>&1; then
        user_log "intento «brew install go»…"
        brew_install go && command -v go >/dev/null 2>&1 \
            && { user_log "go listo vía brew."; return 0; }
    fi
    user_warn "falta Go para compilar el backend (instala go en tu espacio de usuario)."
    return 1
}

# --- Módulos QML de Qt6 en usuario si el sistema no los trae ----------------
user_qml_modules() {
    local mod
    for mod in QtQuick/Effects QtQuick/Layouts QtQuick/Shapes; do
        if [ -d "/usr/lib/qt6/qml/$mod" ] || [ -d "/usr/lib64/qt6/qml/$mod" ] \
            || [ -d "/usr/lib/x86_64-linux-gnu/qt6/qml/$mod" ] \
            || [ -d "$USER_QML_DIR/$mod" ]; then
            continue
        fi
        user_warn "falta el módulo QML $mod en las rutas habituales del sistema."
        user_warn "Copia esa carpeta a $USER_QML_DIR desde un sistema con el mismo Qt"
        user_warn "o instala el paquete qt6-declarative: sin ella el dock y las sombras no renderizan."
        return 1
    done
    return 0
}

# --- PATH: ~/.local/bin primero (el servicio de usuario ya lo pone delante) -
user_ensure_path() {
    case ":$PATH:" in
        *":$USER_BIN:"*) ;;
        *) export PATH="$USER_BIN:$PATH"
           user_log "PATH actualizado en esta sesión: $USER_BIN va primero." ;;
    esac
}

# Punto de entrada: lo llama ensure_dependencies() de packaging/install-deps.sh
# en familias inmutables o cuando el gestor no tiene el paquete.
# Nunca devuelve error fatal: install.sh continúa.
user_bootstrap() {
    if [ "${CAPARAZON_USER_BOOTSTRAP:-1}" = "0" ] || [ "${CAPARAZON_STEAMOS_BOOTSTRAP:-1}" = "0" ]; then
        user_warn "bootstrap de usuario desactivado (solo aviso)."
        return 0
    fi
    user_ensure_path
    # SteamOS ya empaqueta quickshell, matugen y las utilidades en su propio
    # repositorio: se extraen en ~/.local (sin sudo, sin compilar, sin tocar
    # /usr). No se intenta Homebrew ni cmake/ninja, que no vienen de serie.
    if [ "${DISTRO_FAMILY:-unknown}" = "steamos" ] \
        && declare -F steamos_stage_runtime >/dev/null 2>&1; then
        user_log "SteamOS: extraigo el runtime de los paquetes del sistema en tu espacio de usuario (persistente); no toco /usr ni desactivo steamos-readonly."
        steamos_stage_runtime || true
        # Si el repo de SteamOS no trajo matugen, se intenta el tarball oficial.
        command -v matugen >/dev/null 2>&1 || user_matugen || true
        # Cava real: si la extraccion del paquete fallo, se intenta compilar.
        if declare -F user_cava_install >/dev/null 2>&1; then
            user_cava_real_present || user_cava_install || true
        fi
        user_go || true
        user_qml_modules || true
        if command -v quickshell >/dev/null 2>&1; then
            user_log "quickshell OK — la shell podrá arrancar."
        else
            user_warn "quickshell sigue sin estar en el PATH: la shell se instala igual y"
            user_warn "arrancará en cuanto lo tengas en ~/.local/bin (ver README)."
        fi
        return 0
    fi
    case "${DISTRO_FAMILY:-unknown}" in
        steamos) user_log "SteamOS: dejo todo el runtime en tu espacio de usuario (persistente); no toco /usr ni desactivo steamos-readonly." ;;
        bazzite) user_log "Bazzite: raíz inmutable (rpm-ostree); dejo todo el runtime en tu espacio de usuario (persistente)." ;;
        nixos)   user_log "NixOS: sin gestor imperativo; dejo el runtime en tu espacio de usuario cuando se puede." ;;
        *)       user_log "sin paquete del gestor para quickshell/matugen: bootstrap en espacio de usuario." ;;
    esac
    user_quickshell || true
    user_matugen || true
    user_go || true
    user_qml_modules || true
    if command -v quickshell >/dev/null 2>&1; then
        user_log "quickshell OK — la shell podrá arrancar."
    else
        user_warn "quickshell sigue sin estar en el PATH: la shell se instala igual y"
        user_warn "arrancará en cuanto lo tengas en ~/.local/bin (ver README)."
    fi
    return 0
}

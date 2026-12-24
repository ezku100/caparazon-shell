#!/bin/sh
# Caparazón Shell — instalador de un solo comando (curl | bash).
# Licencia GPL-3.0.
#
#   curl -fsSL https://raw.githubusercontent.com/ezku100/caparazon-shell/main/install-curl.sh | bash
#
# Repositorio por defecto: ezku100/caparazon-shell.
# Para apuntar a otro fork/rama sin editar el script:
#   CAPARAZON_REPO_URL=https://github.com/USUARIO/caparazon-shell.git
#   CAPARAZON_BRANCH=main
#   CAPARAZON_TARBALL_URL=https://github.com/USUARIO/caparazon-shell/archive/refs/heads/main.tar.gz
#
# Qué hace: clona (o actualiza) este repo en ~/.local/share/caparazon-shell
# —o descarga el tarball si no hay git—, detecta tu distro KDE (Debian/
# Ubuntu, Arch y derivadas, Fedora y derivadas, openSUSE, Gentoo, Void,
# Alpine, SteamOS, Bazzite, NixOS…) e instala las dependencias que falten
# con el gestor correcto, y al final ejecuta el instalador normal
# (install.sh). En sistemas inmutables (SteamOS, Bazzite) NO toca el sistema:
# su raíz es de solo lectura y los paquetes se pierden con cada
# actualización, así que todo el runtime queda en tu espacio de usuario.
# En SteamOS, CAPARAZON_STEAMOS_SYSTEM=1 autoriza además pacman (no
# recomendado: se pierde en el próximo update).
#
# La ruta por defecto es ~/.local/share/caparazon-shell; se puede cambiar
# con CAPARAZON_HOME.
#
# Uso avanzado: pasa los mismos argumentos que install.sh, p.ej.
#   curl -fsSL .../install-curl.sh | bash -s -- -y
set -eu

# Repositorio por defecto; se puede sobrescribir por entorno.
BRANCH="${CAPARAZON_BRANCH:-}"
REPO_URL="${CAPARAZON_REPO_URL:-https://github.com/ezku100/caparazon-shell.git}"
TARBALL_URL="${CAPARAZON_TARBALL_URL:-https://github.com/ezku100/caparazon-shell/archive/refs/heads/${BRANCH:-main}.tar.gz}"
DEST="${CAPARAZON_HOME:-$HOME/.local/share/caparazon-shell}"

log() { printf '\033[1m[caparazon]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[aviso]\033[0m %s\n' "$*" >&2; }
die() { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; exit 1; }

export GIT_TERMINAL_PROMPT="${GIT_TERMINAL_PROMPT:-0}"

# --- Detectar la familia (misma lógica que distro-detect.sh) ---------------
os_release="${CAPARAZON_OS_RELEASE:-/etc/os-release}"
[ -r "$os_release" ] || os_release="/usr/lib/os-release"
distro_id=""; family="unknown"
if [ -r "$os_release" ]; then
    distro_id="$(sed -n 's/^ID=//p' "$os_release" | head -n1 | tr -d '"'"'" | tr '[:upper:]' '[:lower:]')"
    id_like="$(sed -n 's/^ID_LIKE=//p' "$os_release" | head -n1 | tr -d '"'"'" | tr '[:upper:]' '[:lower:]')"
    case "$distro_id" in
        steamos) family="steamos" ;;
        bazzite) family="bazzite" ;;
        nixos)   family="nixos" ;;
        *)
            for candidate in "$distro_id" $id_like; do
                case "$candidate" in
                    debian|ubuntu|linuxmint|pop|elementary|zorin|kali|raspbian|deepin|mx|parrot) family="debian"; break ;;
                    arch|manjaro|endeavouros|garuda|cachyos|artix|archlinux|rebornos) family="arch"; break ;;
                    fedora|rhel|centos|rocky|almalinux|nobara|ultramarine) family="fedora"; break ;;
                    opensuse*|sles|sled|opensuse) family="opensuse"; break ;;
                    gentoo) family="gentoo"; break ;;
                    void) family="void"; break ;;
                    alpine) family="alpine"; break ;;
                esac
            done ;;
    esac
fi
if [ "${CAPARAZON_DETECT_ONLY:-0}" = "1" ]; then
    printf '%s\n' "$family"
    exit 0
fi
log "Distro detectada: ${distro_id:-desconocida} (familia: $family)"

if [ "$family" = "steamos" ]; then
    warn "SteamOS: su raíz es de solo lectura. Los paquetes del sistema instalados"
    warn "aquí se PIERDEN en cada actualización de SteamOS."
    warn "Por defecto este instalador NO toca el sistema en SteamOS: solo deja el"
    warn "runtime en tu espacio de usuario (persistente). Si aun así quieres"
    warn "pacman del sistema, usa CAPARAZON_STEAMOS_SYSTEM=1 (no recomendado)."
    if [ "${CAPARAZON_STEAMOS_SYSTEM:-0}" != "1" ]; then
        log "Continúo en modo «solo espacio de usuario» para SteamOS."
    else
        warn "CAPARAZON_STEAMOS_SYSTEM=1: sí voy a instalar paquetes del sistema."
    fi
fi

if [ "$family" = "bazzite" ]; then
    warn "Bazzite: raíz inmutable (rpm-ostree). «dnf install» sobre /usr fallaría;"
    warn "dejo el runtime en tu espacio de usuario (Homebrew/~/.local), que persiste."
fi

if [ -e /run/ostree-booted ] || command -v rpm-ostree >/dev/null 2>&1; then
    if [ "$family" != "bazzite" ] && [ "$family" != "steamos" ]; then
        warn "Sistema ostree detectado: trato el runtime como espacio de usuario."
    fi
fi

# --- Descargar o actualizar el proyecto -------------------------------------
# Con git: clon/pull. Sin git: tarball (luego install.sh pedirá git como
# dependencia del gestor, no como condición para llegar hasta aquí).
if command -v git >/dev/null 2>&1; then
    if [ -d "$DEST/.git" ]; then
        log "Actualizando Caparazón Shell en $DEST"
        if [ -n "$BRANCH" ]; then
            git -C "$DEST" pull --ff-only origin "$BRANCH" \
                || warn "no pude actualizar $DEST (¿sin red o cambios locales?); sigo con lo local."
        else
            git -C "$DEST" pull --ff-only \
                || warn "no pude actualizar $DEST (¿sin red o cambios locales?); sigo con lo local."
        fi
    elif [ -e "$DEST/shell.qml" ]; then
        log "Reutilizo la copia existente en $DEST"
    else
        log "Clonando Caparazón Shell en $DEST"
        mkdir -p "$(dirname "$DEST")"
        rm -rf "$DEST"
        if [ -n "$BRANCH" ]; then
            git clone --depth 1 --branch "$BRANCH" "$REPO_URL" "$DEST" \
                || die "no pude clonar $REPO_URL ($BRANCH). Revisa la conexión o CAPARAZON_REPO_URL."
        else
            git clone --depth 1 "$REPO_URL" "$DEST" \
                || die "no pude clonar $REPO_URL (revisa la conexión o CAPARAZON_REPO_URL)."
        fi
    fi
else
    warn "sin git en el PATH: descargo el tarball en lugar de clonar."
    if [ ! -f "$DEST/shell.qml" ]; then
        command -v curl >/dev/null 2>&1 || command -v wget >/dev/null 2>&1 \
            || die "necesito git, curl o wget para descargar el proyecto."
        tmp="$(mktemp -d)"
        trap 'rm -rf "$tmp"' EXIT
        if command -v curl >/dev/null 2>&1; then
            curl -fsSL "$TARBALL_URL" -o "$tmp/repo.tar.gz" \
                || die "no pude descargar $TARBALL_URL."
        else
            wget -qO "$tmp/repo.tar.gz" "$TARBALL_URL" \
                || die "no pude descargar $TARBALL_URL."
        fi
        mkdir -p "$(dirname "$DEST")"
        rm -rf "$DEST"
        # El tarball de GitHub trae una carpeta raíz con el nombre del repo
        # (caparazon-shell-main/, caparazon-shell-main/…). No dependemos del nombre:
        # buscamos la carpeta que contiene install.sh y shell.qml.
        tar -xzf "$tmp/repo.tar.gz" -C "$tmp" \
            || die "no pude descomprimir el tarball."
        src=""
        for candidate in "$tmp"/*/; do
            candidate="${candidate%/}"
            if [ -f "$candidate/install.sh" ] && [ -f "$candidate/shell.qml" ]; then
                src="$candidate"
                break
            fi
        done
        [ -n "$src" ] || die "el tarball no trae la carpeta esperada (install.sh y shell.qml)."
        mkdir -p "$DEST"
        cp -a "$src"/. "$DEST"/
        rm -rf "$tmp"
        trap - EXIT
    else
        log "Reutilizo la copia existente en $DEST"
    fi
fi

# Alpine y otras imágenes mínimas pueden no traer bash; install.sh sí lo usa.
ensure_bash() {
    if command -v bash >/dev/null 2>&1; then
        return 0
    fi
    if command -v apk >/dev/null 2>&1; then
        if [ "$(id -u)" = "0" ]; then
            apk add --no-cache bash >/dev/null 2>&1 || true
        elif command -v sudo >/dev/null 2>&1; then
            sudo apk add --no-cache bash >/dev/null 2>&1 || true
        elif command -v doas >/dev/null 2>&1; then
            doas apk add --no-cache bash >/dev/null 2>&1 || true
        fi
    fi
    command -v bash >/dev/null 2>&1 \
        || die "falta bash; instálalo con tu gestor (Alpine: apk add bash; Void: xbps-install -S bash) y vuelve a ejecutar el instalador."
}

# --- Delegar en el instalador normal ----------------------------------------
# install.sh detecta la familia, instala dependencias (packaging/) y copia la
# shell + servicio de usuario. En sistemas inmutables no toca el sistema.
cd "$DEST"
ensure_bash
log "Ejecutando el instalador de Caparazón Shell…"
# Redirigir stdin a la terminal sólo al lanzar install.sh: si se hace antes,
# bash deja de leer el resto del script que llega por la tubería de curl.
if ( : </dev/tty ) 2>/dev/null; then
    exec bash ./install.sh "$@" </dev/tty
fi
exec bash ./install.sh "$@"

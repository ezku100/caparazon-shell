#!/usr/bin/env bash
# Detecta la familia de la distro para el instalador multiplataforma.
# Lo lee install.sh: define
#   DISTRO_ID, DISTRO_FAMILY, DISTRO_PRETTY, DISTRO_VERSION_ID,
#   DISTRO_IMMUTABLE (1 si el sistema es inmutable: ostree/SteamOS/NixOS),
#   DISTRO_MANAGER (apt|pacman|dnf|zypper|emerge|xbps|apk|brew|rpm-ostree|none)
#
# Familias: debian, arch, fedora, opensuse, gentoo, void, alpine,
#           steamos, bazzite, nixos, unknown.
# SteamOS/Bazzite/NixOS se detectan por ID exacto ANTES que por su base
# (SteamOS es Arch por dentro; Bazzite es Fedora Atomic): su raíz es de
# solo lectura y tratarlos como la base rompería el sistema.
detect_distro() {
    local os_release="${CAPARAZON_OS_RELEASE:-/etc/os-release}"
    DISTRO_ID="" DISTRO_FAMILY="unknown" DISTRO_PRETTY="" DISTRO_VERSION_ID=""
    DISTRO_IMMUTABLE=0 DISTRO_MANAGER="none"
    if [ ! -r "$os_release" ] && [ -r /usr/lib/os-release ]; then
        os_release="/usr/lib/os-release"
    fi
    if [ -r "$os_release" ]; then
        DISTRO_ID="$(sed -n 's/^ID=//p' "$os_release" | head -n1 | tr -d '"'"'" | tr '[:upper:]' '[:lower:]')"
        DISTRO_PRETTY="$(sed -n 's/^PRETTY_NAME=//p' "$os_release" | head -n1 | tr -d '"')"
        DISTRO_VERSION_ID="$(sed -n 's/^VERSION_ID=//p' "$os_release" | head -n1 | tr -d '"')"
        local id_like
        id_like="$(sed -n 's/^ID_LIKE=//p' "$os_release" | head -n1 | tr -d '"'"'" | tr '[:upper:]' '[:lower:]')"
        # IDs exactos con raíz inmutable: mandan sobre ID_LIKE.
        case "$DISTRO_ID" in
            steamos) DISTRO_FAMILY="steamos"; DISTRO_MANAGER="pacman"; DISTRO_IMMUTABLE=1; _detect_immutable; return 0 ;;
            bazzite) DISTRO_FAMILY="bazzite"; DISTRO_MANAGER="brew"; DISTRO_IMMUTABLE=1; _detect_immutable; return 0 ;;
            nixos)   DISTRO_FAMILY="nixos";   DISTRO_MANAGER="none";  DISTRO_IMMUTABLE=1; return 0 ;;
        esac
        local candidate
        for candidate in "$DISTRO_ID" $id_like; do
            case "$candidate" in
                debian|ubuntu|linuxmint|pop|elementary|zorin|kali|raspbian|deepin|mx|parrot)
                    DISTRO_FAMILY="debian"; DISTRO_MANAGER="apt" ;;
                arch|manjaro|endeavouros|garuda|cachyos|artix|archlinux|rebornos)
                    DISTRO_FAMILY="arch"; DISTRO_MANAGER="pacman" ;;
                fedora|rhel|centos|rocky|almalinux|nobara|ultramarine)
                    DISTRO_FAMILY="fedora"; DISTRO_MANAGER="dnf" ;;
                opensuse*|sles|sled|opensuse)
                    DISTRO_FAMILY="opensuse"; DISTRO_MANAGER="zypper" ;;
                gentoo)
                    DISTRO_FAMILY="gentoo"; DISTRO_MANAGER="emerge" ;;
                void)
                    DISTRO_FAMILY="void"; DISTRO_MANAGER="xbps" ;;
                alpine)
                    DISTRO_FAMILY="alpine"; DISTRO_MANAGER="apk" ;;
                *) continue ;;
            esac
            _detect_immutable
            return 0
        done
    fi
    _detect_immutable
}

# Un sistema es inmutable si arranca de una imagen ostree (Bazzite, Kinoite,
# Silverblue...), si es SteamOS o si se detecta rpm-ostree en el PATH.
# En ese caso el instalador nunca usa el gestor del sistema por defecto:
# todo el runtime va a $HOME (ver packaging/user-bootstrap.sh).
_detect_immutable() {
    if [ -e /run/ostree-booted ] || [ -e /ostree ] || command -v rpm-ostree >/dev/null 2>&1; then
        DISTRO_IMMUTABLE=1
        if [ "$DISTRO_FAMILY" = "fedora" ]; then
            DISTRO_MANAGER="rpm-ostree"
        fi
    fi
    if [ "$DISTRO_FAMILY" = "steamos" ] || [ "$DISTRO_FAMILY" = "bazzite" ] || [ "$DISTRO_FAMILY" = "nixos" ]; then
        DISTRO_IMMUTABLE=1
    fi
}

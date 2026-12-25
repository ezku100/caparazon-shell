#!/usr/bin/env bash
# Instala las dependencias de Caparazón Shell según la familia de la distro.
# Lo llama install.sh justo antes de require_*; si la familia es "unknown" o
# una dependencia no tiene paquete (quickshell/matugen en SteamOS/Bazzite),
# avisa con el remedio exacto y deja que el instalador siga: la shell se
# copia igual y el servicio avisa si quickshell no aparece en el PATH.
#
# Sistemas inmutables (SteamOS, Bazzite/Fedora Atomic, NixOS): la raíz va en
# solo lectura. Este script NUNCA desactiva steamos-readonly ni usa
# dnf/pacman sobre /usr por su cuenta: corre el bootstrap de usuario
# (packaging/user-bootstrap.sh) que deja todo en $HOME.
#
# Debian/Ubuntu stock no traen quickshell ni matugen en repos oficiales:
# ensure_repo() añade el repo de Dux Labs (OBS en Debian Testing/Sid, PPA en
# Ubuntu) igual que pide el README a mano. Fedora <44 usa el COPR oficial de
# Quickshell. Si el paquete sigue sin existir, se cae al bootstrap de usuario.
set -u

# Bootstrap de usuario (todo en $HOME, persistente). Se carga siempre; solo
# se ejecuta desde ensure_dependencies() cuando toca.
# shellcheck source=/dev/null
source "${BASH_SOURCE[0]%/*}/user-bootstrap.sh" 2>/dev/null || true
# Compatibilidad con el nombre antiguo del bootstrap de SteamOS.
if declare -F steamos_bootstrap >/dev/null 2>&1; then :; fi

DEPS_REQUIRED=(quickshell qml6-module-qtquick-effects qml6-module-qtquick-layouts
    qml6-module-qtquick-shapes qml6-module-qtmultimedia python3 go inotifywait
    flock git wl-paste)
DEPS_KDE=(kreadconfig6)
DEPS_OPTIONAL=(matugen curl mpv cava ddcutil qdbus6 gdbus dbus-monitor
    kscreen-doctor xdg-user-dir flatpak)
# Comandos que NO son ejecutables: su check es de importabilidad, no de PATH.
DEPS_MODULES=(qml6-module-qtquick-effects qml6-module-qtquick-layouts
    qml6-module-qtquick-shapes qml6-module-qtmultimedia)

# --- sudo/doas --------------------------------------------------------------
_have_priv() {
    [ "$(id -u)" = "0" ] && return 0
    command -v sudo >/dev/null 2>&1 && return 0
    command -v doas >/dev/null 2>&1 && return 0
    return 1
}
_priv() {
    if [ "$(id -u)" = "0" ]; then "$@"
    elif command -v sudo >/dev/null 2>&1; then sudo "$@"
    elif command -v doas >/dev/null 2>&1; then doas "$@"
    else echo "AVISO: sin sudo/doas para: $*" >&2; return 1; fi
}

# --- Comprobación real de presencia -----------------------------------------
# Devuelve 0 si la dependencia ya funciona en este sistema.
dep_present() {
    local cmd="$1"
    case "$cmd" in
        qml6-module-qtquick-effects) _qml_dir_ok Effects ;;
        qml6-module-qtquick-layouts) _qml_dir_ok Layouts ;;
        qml6-module-qtquick-shapes) _qml_dir_ok Shapes ;;
        qml6-module-qtmultimedia) _qml_top_ok Multimedia ;;
        git) command -v git >/dev/null 2>&1 ;;
        *) command -v "$cmd" >/dev/null 2>&1 ;;
    esac
}

_qml_dir_ok() {
    local mod="$1" base
    for base in "${QML2_IMPORT_PATH:-}" \
                "/usr/lib/qt6/qml" "/usr/lib64/qt6/qml" \
                "/usr/lib/x86_64-linux-gnu/qt6/qml" \
                "${HOME}/.local/lib/qt6/qml"; do
        [ -n "$base" ] && [ -d "$base/QtQuick/$mod" ] && return 0
    done
    # Fallback: qmlimportscanner/qmake6 si existen.
    if command -v qmake6 >/dev/null 2>&1; then
        base="$(qmake6 -query QT_INSTALL_QML 2>/dev/null || true)"
        [ -n "$base" ] && [ -d "$base/QtQuick/$mod" ] && return 0
    fi
    return 1
}

_qml_top_ok() {
    local mod="$1" base
    for base in "${QML2_IMPORT_PATH:-}" \
                "/usr/lib/qt6/qml" "/usr/lib64/qt6/qml" \
                "/usr/lib/x86_64-linux-gnu/qt6/qml" \
                "${HOME}/.local/lib/qt6/qml"; do
        [ -n "$base" ] && [ -d "$base/Qt$mod" ] && return 0
    done
    if command -v qmake6 >/dev/null 2>&1; then
        base="$(qmake6 -query QT_INSTALL_QML 2>/dev/null || true)"
        [ -n "$base" ] && [ -d "$base/Qt$mod" ] && return 0
    fi
    return 1
}

_pkg_for() {  # comando -> paquete en la familia actual ("" si no existe)
    local cmd="$1"
    case "$cmd" in
        quickshell) case "$DISTRO_FAMILY" in debian|arch|fedora|opensuse|void|alpine) echo quickshell;; gentoo) echo gui-apps/quickshell;; *) echo "";; esac ;;
        matugen) case "$DISTRO_FAMILY" in debian|arch|fedora|opensuse|void|alpine) echo matugen;; gentoo) echo gui-apps/matugen;; *) echo "";; esac ;;
        qml6-module-qtquick-effects|qml6-module-qtquick-layouts|qml6-module-qtquick-shapes)
            case "$DISTRO_FAMILY" in
                debian) echo "$cmd" ;;
                arch) echo qt6-declarative ;;
                fedora|opensuse) echo qt6-declarative ;;
                gentoo) echo dev-qt/qtdeclarative ;;
                void) echo qt6-declarative ;;
                alpine) echo qt6-qtdeclarative ;;
                *) echo "" ;;
            esac ;;
        qml6-module-qtmultimedia)
            case "$DISTRO_FAMILY" in
                debian) echo qml6-module-qtmultimedia ;;
                arch|opensuse|void) echo qt6-multimedia ;;
                fedora|alpine) echo qt6-qtmultimedia ;;
                gentoo) echo dev-qt/qtmultimedia ;;
                *) echo "" ;;
            esac ;;
        python3) case "$DISTRO_FAMILY" in arch|steamos) echo python;; gentoo) echo dev-lang/python;; *) echo python3;; esac ;;
        go) case "$DISTRO_FAMILY" in debian) echo golang-go;; arch|opensuse|void|alpine) echo go;; fedora) echo golang;; gentoo) echo dev-lang/go;; *) echo "";; esac ;;
        inotifywait) case "$DISTRO_FAMILY" in gentoo) echo dev-util/inotify-tools;; *) echo inotify-tools;; esac ;;
        flock) case "$DISTRO_FAMILY" in gentoo) echo sys-apps/util-linux;; *) echo util-linux;; esac ;;
        git) case "$DISTRO_FAMILY" in gentoo) echo dev-vcs/git;; *) echo git;; esac ;;
        wl-paste) case "$DISTRO_FAMILY" in gentoo) echo gui-apps/wl-clipboard;; *) echo wl-clipboard;; esac ;;
        kreadconfig6) case "$DISTRO_FAMILY" in debian) echo libkf6config-bin;; arch) echo kconfig;; fedora|opensuse|bazzite|alpine) echo kf6-kconfig;; gentoo) echo kde-frameworks/kconfig;; void) echo kconfig;; *) echo "";; esac ;;
        kbuildsycoca6) case "$DISTRO_FAMILY" in debian) echo libkf6service-bin;; arch|void) echo kservice;; fedora|opensuse|bazzite|alpine) echo kf6-kservice;; gentoo) echo kde-frameworks/kservice;; *) echo "";; esac ;;
        curl) case "$DISTRO_FAMILY" in gentoo) echo net-misc/curl;; *) echo curl;; esac ;;
        mpv) case "$DISTRO_FAMILY" in gentoo) echo media-video/mpv;; *) echo mpv;; esac ;;
        cava) case "$DISTRO_FAMILY" in gentoo) echo media-sound/cava;; *) echo cava;; esac ;;
        ddcutil) case "$DISTRO_FAMILY" in gentoo) echo sys-apps/ddcutil;; *) echo ddcutil;; esac ;;
        qdbus6) case "$DISTRO_FAMILY" in debian) echo qdbus-qt6;; arch|void) echo qt6-tools;; fedora|opensuse|bazzite|alpine) echo qt6-qttools;; gentoo) echo dev-qt/qttools;; *) echo "";; esac ;;
        gdbus) case "$DISTRO_FAMILY" in debian) echo libglib2.0-bin;; gentoo) echo dev-libs/glib;; void|alpine) echo glib;; *) echo glib2;; esac ;;
        dbus-monitor) case "$DISTRO_FAMILY" in debian) echo dbus-bin;; fedora|bazzite) echo dbus-tools;; opensuse) echo dbus-1;; gentoo) echo sys-apps/dbus;; void|alpine|arch|steamos) echo dbus;; *) echo "";; esac ;;
        kscreen-doctor) case "$DISTRO_FAMILY" in debian) echo libkscreen-bin;; arch|fedora|opensuse|bazzite|void|alpine) echo libkscreen;; gentoo) echo kde-plasma/libkscreen;; *) echo "";; esac ;;
        xdg-user-dir) case "$DISTRO_FAMILY" in gentoo) echo x11-misc/xdg-user-dirs;; *) echo xdg-user-dirs;; esac ;;
        flatpak) case "$DISTRO_FAMILY" in gentoo) echo sys-apps/flatpak;; *) echo flatpak;; esac ;;
        *) echo "" ;;
    esac
}

# --- Repositorios extra para quickshell/matugen ------------------------------
ensure_repo() {
    case "$DISTRO_FAMILY" in
        debian)
            # Dux Labs: OBS en Debian Testing/Sid, PPA en Ubuntu.
            if command -v quickshell >/dev/null 2>&1; then return 0; fi
            if command -v apt-get >/dev/null 2>&1 && _have_priv; then
                if [ -n "${DISTRO_ID:-}" ] && [ "$DISTRO_ID" != "debian" ] \
                    && [ "$DISTRO_ID" != "ubuntu" ] && [ "${DISTRO_ID_LIKE:-}" != *"ubuntu"* ]; then
                    : # derivada: el OBS de Debian suele valer; si falla, el paquete no se instala
                fi
                if command -v add-apt-repository >/dev/null 2>&1 \
                    && [ "${CAPARAZON_OS_RELEASE:-/etc/os-release}" = "/etc/os-release" ]; then
                    _priv add-apt-repository -y ppa:duxlabs/dux-repo >/dev/null 2>&1 || true
                fi
                case "${DISTRO_VERSION_ID:-}" in
                    trixie|13|forky|sid|testing|unstable|"")
                        _priv install -dm755 /etc/apt/keyrings 2>/dev/null || true
                        if command -v curl >/dev/null 2>&1 && command -v gpg >/dev/null 2>&1; then
                            curl -fsSL https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Testing/Release.key \
                                | gpg --dearmor 2>/dev/null \
                                | _priv tee /etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg >/dev/null || true
                            printf 'deb [signed-by=/etc/apt/keyrings/home-duxlabs-dev-dux-repo.gpg] https://download.opensuse.org/repositories/home:/duxlabs-dev:/dux-repo/Debian_Testing/ /\n' \
                                | _priv tee /etc/apt/sources.list.d/dux-repo.list >/dev/null || true
                        fi ;;
                    *) : ;;
                esac
            fi ;;
        fedora)
            # F44+ trae quickshell oficial; antes: COPR errornointernet/quickshell.
            if command -v quickshell >/dev/null 2>&1; then return 0; fi
            case "${DISTRO_VERSION_ID:-}" in
                44|45|46|rawhide) ;;
                *) _priv dnf copr enable -y errornointernet/quickshell >/dev/null 2>&1 || true ;;
            esac ;;
        *) : ;;
    esac
}

_install_pkgs() {  # instala la lista con el gestor de la familia
    local pkgs=("$@")
    [ "${#pkgs[@]}" -gt 0 ] || return 0
    case "$DISTRO_FAMILY" in
        debian)
            command -v apt-get >/dev/null 2>&1 || { echo "AVISO: no hay apt-get en el PATH." >&2; return 1; }
            _priv apt-get update -y >/dev/null 2>&1 || true
            # Por paquete: un nombre malo no tumba la tanda entera.
            local p; for p in "${pkgs[@]}"; do
                _priv apt-get install -y "$p" >/dev/null 2>&1 \
                    || echo "AVISO: no pude instalar «$p» (¿existe en tus repos?)." >&2
            done ;;
        arch)
            command -v pacman >/dev/null 2>&1 || { echo "AVISO: no hay pacman en el PATH." >&2; return 1; }
            _priv pacman -Sy --noconfirm --needed "${pkgs[@]}" ;;
        fedora)
            command -v dnf >/dev/null 2>&1 || { echo "AVISO: no hay dnf en el PATH." >&2; return 1; }
            _priv dnf install -y "${pkgs[@]}" ;;
        opensuse)
            command -v zypper >/dev/null 2>&1 || { echo "AVISO: no hay zypper en el PATH." >&2; return 1; }
            _priv zypper --non-interactive install "${pkgs[@]}" ;;
        gentoo)
            command -v emerge >/dev/null 2>&1 || { echo "AVISO: no hay emerge en el PATH." >&2; return 1; }
            _priv emerge --ask=n "${pkgs[@]}" ;;
        void)
            command -v xbps-install >/dev/null 2>&1 || { echo "AVISO: no hay xbps-install en el PATH." >&2; return 1; }
            _priv xbps-install -Sy "${pkgs[@]}" ;;
        alpine)
            command -v apk >/dev/null 2>&1 || { echo "AVISO: no hay apk en el PATH." >&2; return 1; }
            _priv apk add --no-cache "${pkgs[@]}" ;;
        steamos)
            # Solo con consentimiento explícito: la raíz es de solo lectura y
            # todo lo instalado ahí desaparece con la próxima actualización.
            if [ "${CAPARAZON_STEAMOS_SYSTEM:-0}" != "1" ]; then
                echo "AVISO (SteamOS): no instalo paquetes del sistema sin CAPARAZON_STEAMOS_SYSTEM=1." >&2
                echo "       La raíz de SteamOS es de solo lectura y los paquetes se pierden" >&2
                echo "       en cada actualización. Ver la sección SteamOS del README." >&2
                return 1
            fi
            _priv steamos-readonly disable || true
            _priv pacman -Sy --noconfirm --needed "${pkgs[@]}" ;;
        bazzite)
            # Bazzite es Fedora Atomic: dnf sobre /usr falla con ROFS.
            # Vía persistente: Homebrew (ver user-bootstrap.sh).
            echo "AVISO (Bazzite): raíz inmutable; no uso dnf sobre /usr." >&2
            echo "       Uso Homebrew en espacio de usuario (persiste tras actualizar)." >&2
            return 1 ;;
        nixos)
            echo "AVISO (NixOS): sin gestor imperativo; instala con home-manager/nix-shell" >&2
            echo "       y vuelve a ejecutar: quickshell, matugen, qt6.qtdeclarative…" >&2
            return 1 ;;
        *)
            echo "AVISO: familia '$DISTRO_FAMILY' desconocida; instala a mano: ${pkgs[*]}" >&2
            return 1 ;;
    esac
}

# Instala lo que falte de la lista dada; los que no tengan paquete en esta
# familia se avisan con el remedio (bootstrap de usuario).
install_missing_deps() {
    local -a want=("$@") pkgs=() nopkg=() cmd pkg
    for cmd in "${want[@]}"; do
        dep_present "$cmd" && continue
        pkg="$(_pkg_for "$cmd")"
        if [ -n "$pkg" ]; then pkgs+=("$pkg"); else nopkg+=("$cmd"); fi
    done
    if [ "${#nopkg[@]}" -gt 0 ]; then
        echo "AVISO: sin paquete accionable en '$DISTRO_FAMILY' para: ${nopkg[*]}" >&2
        echo "       Quickshell y matugen se dejan en ~/.local con el bootstrap de usuario" >&2
        echo "       (ver README). La shell se instala igual; sin ellos no arranca." >&2
    fi
    [ "${#pkgs[@]}" -gt 0 ] && _install_pkgs "${pkgs[@]}" || true
}

# Flathub + grabadora de pantalla (la función que el README prometía).
ensure_flatpak_recorder() {
    command -v flatpak >/dev/null 2>&1 || return 0
    flatpak remote-add --if-not-exists --user flathub \
        https://dl.flathub.org/repo/flathub.flatpakrepo >/dev/null 2>&1 || true
    if ! flatpak info --user com.dec05eba.gpu_screen_recorder >/dev/null 2>&1 \
        && ! flatpak info com.dec05eba.gpu_screen_recorder >/dev/null 2>&1; then
        flatpak install -y --user flathub com.dec05eba.gpu_screen_recorder >/dev/null 2>&1 \
            || echo "AVISO: no pude instalar GPU Screen Recorder (grabación de pantalla)." >&2
    fi
}

# Comando exacto para instalar paquetes de una familia (para mensajes).
install_hint() {
    local -a pkgs=("$@")
    [ "${#pkgs[@]}" -gt 0 ] || { printf 'nada\n'; return 0; }
    # Filtra vacíos (paquetes sin nombre en esta familia).
    local -a real=()
    local p
    for p in "${pkgs[@]}"; do [ -n "$p" ] && real+=("$p"); done
    [ "${#real[@]}" -gt 0 ] || { printf 'nada\n'; return 0; }
    pkgs=("${real[@]}")
    case "$DISTRO_FAMILY" in
        debian) printf 'sudo apt install %s\n' "${pkgs[*]}" ;;
        arch|steamos) printf 'sudo pacman -S %s\n' "${pkgs[*]}" ;;
        fedora|bazzite) printf 'sudo dnf install %s\n' "${pkgs[*]}" ;;
        opensuse) printf 'sudo zypper install %s\n' "${pkgs[*]}" ;;
        gentoo) printf 'sudo emerge %s\n' "${pkgs[*]}" ;;
        void) printf 'sudo xbps-install -S %s\n' "${pkgs[*]}" ;;
        alpine) printf 'sudo apk add %s\n' "${pkgs[*]}" ;;
        nixos) printf 'nix-shell -p %s\n' "${pkgs[*]}" ;;
        *) printf 'instala con tu gestor: %s\n' "${pkgs[*]}" ;;
    esac
}

# Punto de entrada que llama install.sh: requeridos (+KDE si toca) primero,
# opcionales después sin bloquear nunca.
ensure_dependencies() {
    # CAPARAZON_SKIP_DEPS=1: no tocar el gestor de paquetes ni descargar nada
    # (pruebas, entornos sin sudo o instalaciones a mano). Solo avisa lo que
    # falta. Se comprueba antes del bootstrap para no salir a la red en tests.
    if [ "${CAPARAZON_SKIP_DEPS:-0}" = "1" ]; then
        echo "AVISO: CAPARAZON_SKIP_DEPS=1: no instalo dependencias, solo aviso." >&2
        local -a all=("${DEPS_REQUIRED[@]}")
        if is_kde_session; then all+=("${DEPS_KDE[@]}"); fi
        local cmd
        for cmd in "${all[@]}"; do
            dep_present "$cmd" || echo "AVISO: falta $cmd (paquete: $(_pkg_for "$cmd"))." >&2
        done
        return 0
    fi
    # Sistemas inmutables: bootstrap completo en espacio de usuario.
    # Nunca toca /usr salvo CAPARAZON_STEAMOS_SYSTEM=1 en SteamOS.
    if [ "${DISTRO_FAMILY:-}" = "steamos" ] || [ "${DISTRO_FAMILY:-}" = "bazzite" ] \
        || [ "${DISTRO_FAMILY:-}" = "nixos" ] || [ "${DISTRO_IMMUTABLE:-0}" = "1" ]; then
        if declare -F user_bootstrap >/dev/null 2>&1; then
            user_bootstrap || true
        fi
        if [ "${DISTRO_FAMILY:-}" = "steamos" ] && [ "${CAPARAZON_STEAMOS_SYSTEM:-0}" != "1" ]; then
            local -a missing=()
            local dep
            for dep in "${DEPS_REQUIRED[@]}"; do
                dep_present "$dep" || missing+=("$dep")
            done
            if is_kde_session; then
                for dep in "${DEPS_KDE[@]}"; do
                    dep_present "$dep" || missing+=("$dep")
                done
            fi
            if [ "${#missing[@]}" -gt 0 ]; then
                echo "AVISO (SteamOS): faltan dependencias en espacio de usuario: ${missing[*]}" >&2
                echo "       La raíz es de solo lectura y no se toca; revisa la red/repos" >&2
                echo "       o instálalas a mano en ~/.local (ver README §7.8)." >&2
            fi
            return 0
        fi
        if [ "${DISTRO_FAMILY:-}" = "steamos" ]; then
            echo "AVISO (SteamOS): CAPARAZON_STEAMOS_SYSTEM=1: además instalo paquetes del" >&2
            echo "       sistema con pacman (se perderán en la próxima actualización)." >&2
        fi
        # Bazzite/NixOS/ostree: no llamar al gestor del sistema.
        case "${DISTRO_FAMILY:-}" in
            steamos) ;;
            *) return 0 ;;
        esac
    fi
    ensure_repo || true
    local -a required=("${DEPS_REQUIRED[@]}")
    if is_kde_session; then required+=("${DEPS_KDE[@]}"); fi
    install_missing_deps "${required[@]}"
    # Si tras el gestor sigue faltando quickshell/matugen, bootstrap de usuario.
    if ! command -v quickshell >/dev/null 2>&1 || ! command -v matugen >/dev/null 2>&1; then
        if declare -F user_bootstrap >/dev/null 2>&1; then
            user_bootstrap || true
        fi
    fi
    install_missing_deps "${DEPS_OPTIONAL[@]}" || true
    ensure_flatpak_recorder || true
}

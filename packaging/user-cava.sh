#!/usr/bin/env bash
# Instala cava REAL en espacio de usuario (sin tocar /usr ni pedir permisos).
#
# SteamOS y las distros inmutables no traen cava en la imagen. Si existe un
# sustituto (por ejemplo un shim Python en ~/.local/bin/cava que habla ASCII),
# este script lo detecta, instala el binario real en
#   ~/.local/opt/cava/bin/cava + ~/.local/opt/cava/lib
# y deja un envoltorio en
#   ~/.local/bin/cava
# conservando el sustituto anterior como ~/.local/bin/cava.shim. Si algo falla
# (sin red, sin paquetes, sin cabeceras de compilacion) no se toca el cava
# existente y se avisa con el motivo.
#
# Orden de intentos:
#   1. paquete de la distro extraido en usuario:
#        pacman -Sp + bsdtar/zstd (SteamOS, Arch)
#        apt-get download + dpkg-deb  (Debian, Ubuntu)
#        dnf download/repoquery + rpm   (Fedora)
#   2. Homebrew si ya esta disponible (Bazzite).
#   3. compilacion desde el tarball oficial de cava en ~/.local/opt/cava.
#
# Uso:
#   bash packaging/user-cava.sh            # instala y verifica
#   bash packaging/user-cava.sh --check    # solo dice si ya hay cava real
#   bash packaging/user-cava.sh --source   # fuerza compilacion desde fuente
#
# Variables utiles:
#   CAPARAZON_CAVA_PREFIX=~/.local/opt/cava   prefijo de instalacion
#   CAPARAZON_CAVA_BIN_DIR=~/.local/bin       donde va el envoltorio
#   CAPARAZON_CAVA_VERSION=1.0.0              tag/tarball oficial
#   CAPARAZON_CAVA_SOURCE_URL=...             URL del tarball (espejo/pruebas)
#   CAPARAZON_CAVA_FORCE_SOURCE=1             salta los paquetes de la distro
#   CAPARAZON_CAVA_SKIP_PACKAGES=1            no intenta paquetes, solo fuente
#
# Lo usa packaging/steamos-runtime.sh para su tabla de paquetes y se puede
# invocar suelto en Arch/Debian/Fedora. Nunca eleva privilegios ni escribe
# fuera del arbol de usuario.
set -u
: "${HOME:?HOME no esta definido}"

CAVA_PREFIX="${CAPARAZON_CAVA_PREFIX:-${HOME}/.local/opt/cava}"
CAVA_USER_BIN="${CAPARAZON_CAVA_BIN_DIR:-${HOME}/.local/bin}"
CAVA_VERSION="${CAPARAZON_CAVA_VERSION:-1.0.0}"
CAVA_SOURCE_URL="${CAPARAZON_CAVA_SOURCE_URL:-https://github.com/karlstav/cava/releases/download/${CAVA_VERSION}/cava-${CAVA_VERSION}.tar.gz}"
CAVA_WRAPPER_MARK="# caparazon-cava-wrapper"
CAVA_TARGET_MARK="# caparazon-cava-target="

user_cava_log() { printf '[caparazon/cava] %s\n' "$*"; }
user_cava_warn() { printf '[caparazon/cava] aviso: %s\n' "$*" >&2; }

# --- Deteccion: binario real vs shim ---------------------------------------
# Un cava real es un ELF (o un envoltorio nuestro que apunta a uno). El shim
# historico es un script Python que imprime lineas ASCII por stdout; no vale
# como cava real aunque responda a `command -v`.
_user_cava_is_elf() {
    local magic
    [ -f "$1" ] || return 1
    command -v od >/dev/null 2>&1 || return 1
    magic="$(od -An -tx1 -N4 "$1" 2>/dev/null | tr -d ' \n')"
    [ "$magic" = "7f454c46" ]
}

_user_cava_wrapper_target() {
    local line
    [ -r "$1" ] || return 1
    while IFS= read -r line; do
        case "$line" in
            "${CAVA_TARGET_MARK}"*)
                printf '%s\n' "${line#${CAVA_TARGET_MARK}}"
                return 0
                ;;
        esac
    done < "$1"
    return 1
}

user_cava_is_real() {
    local path="${1:-}" target
    [ -n "$path" ] && [ -f "$path" ] && [ -x "$path" ] || return 1
    _user_cava_is_elf "$path" && return 0
    target="$(_user_cava_wrapper_target "$path" 2>/dev/null || true)"
    if [ -n "$target" ] && [ -f "$target" ] && [ -x "$target" ]; then
        return 0
    fi
    return 1
}

user_cava_find_real() {
    local path
    for path in \
        "${CAVA_PREFIX}/bin/cava" \
        "${CAVA_USER_BIN}/cava" \
        "${HOME}/.local/opt/caparazon-steamos/bin/cava" \
        "$(command -v cava 2>/dev/null || true)" \
        /usr/bin/cava \
        /usr/local/bin/cava; do
        [ -n "$path" ] || continue
        if user_cava_is_real "$path"; then
            printf '%s\n' "$path"
            return 0
        fi
    done
    return 1
}

user_cava_real_present() {
    user_cava_find_real >/dev/null 2>&1
}

# --- Instalacion desde un arbol extraido ------------------------------------
_user_cava_copy_libs() {
    local root="$1" dest="$2" dir entry base
    mkdir -p "$dest" 2>/dev/null || return 1
    for dir in "$root/usr/lib" "$root/usr/lib64" "$root/usr/local/lib"; do
        [ -d "$dir" ] || continue
        for entry in "$dir"/lib*.so*; do
            [ -e "$entry" ] || [ -L "$entry" ] || continue
            base="${entry##*/}"
            case "$base" in
                # El cargador/glibc salen del sistema, no del paquete.
                libc.so*|libm.so*|libdl.so*|libpthread.so*|librt.so*|libresolv.so*|libutil.so*|libanl.so*|libnss_*|ld-linux*)
                    continue
                    ;;
            esac
            cp -a "$entry" "$dest/$base" 2>/dev/null || true
        done
    done
}

_user_cava_check_binary() {
    local binary="$1" libdir="$2" missing
    _user_cava_is_elf "$binary" || return 0
    command -v ldd >/dev/null 2>&1 || return 0
    missing="$(LD_LIBRARY_PATH="$libdir${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
        ldd "$binary" 2>/dev/null \
        | awk '/not found/ { print $1 }' \
        | sort -u | tr '\n' ' ' 2>/dev/null || true)"
    if [ -n "$missing" ]; then
        user_cava_warn "a $binary le faltan bibliotecas: $missing"
        return 1
    fi
    return 0
}

_user_cava_backup_existing() {
    local bindir="$1" dest="$bindir/cava" backup
    [ -e "$dest" ] || [ -L "$dest" ] || return 0
    # No respaldar nuestro propio envoltorio (solo el shim/cava previo).
    if [ -n "$(_user_cava_wrapper_target "$dest" 2>/dev/null || true)" ]; then
        return 0
    fi
    if user_cava_is_real "$dest"; then
        return 0
    fi
    backup="$bindir/cava.shim"
    if [ ! -e "$backup" ]; then
        if cp -p "$dest" "$backup" 2>/dev/null; then
            user_cava_log "cava anterior (shim) conservado en $backup"
        fi
    else
        user_cava_log "respaldo previo del shim intacto en $backup"
    fi
}

_user_cava_write_wrapper() {
    local bindir="$1" prefix="$2"
    local wrapper="$bindir/cava" tmp="$bindir/.cava.caparazon.$$"
    mkdir -p "$bindir" 2>/dev/null || return 1
    cat > "$tmp" <<EOF || return 1
#!/bin/sh
${CAVA_WRAPPER_MARK}: cava real en espacio de usuario (no editar)
${CAVA_TARGET_MARK}${prefix}/bin/cava
CAVA_ROOT="${prefix}"
export LD_LIBRARY_PATH="\$CAVA_ROOT/lib\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
exec "\$CAVA_ROOT/bin/cava" "\$@"
EOF
    chmod 755 "$tmp" 2>/dev/null || { rm -f "$tmp"; return 1; }
    mv -f "$tmp" "$wrapper" 2>/dev/null || { rm -f "$tmp"; return 1; }
}

# Instala cava desde un root ya extraido (usr/bin/cava + usr/lib/*.so*).
# Lo reutiliza steamos-runtime.sh con el arbol que ya bajo para su runtime.
user_cava_install_from_root() {
    local root="$1" prefix="${2:-$CAVA_PREFIX}" bindir="${3:-$CAVA_USER_BIN}"
    local src="$root/usr/bin/cava" staged="$prefix/bin/cava.tmp"

    if [ ! -x "$src" ]; then
        user_cava_warn "el paquete no trae usr/bin/cava ejecutable."
        return 1
    fi
    if user_cava_is_real "$bindir/cava"; then
        user_cava_log "cava real ya presente en $bindir/cava"
        return 0
    fi

    mkdir -p "$prefix/bin" "$prefix/lib" "$bindir" 2>/dev/null || return 1
    cp -a "$src" "$staged" 2>/dev/null && chmod 755 "$staged" 2>/dev/null \
        || { rm -f "$staged"; return 1; }
    _user_cava_copy_libs "$root" "$prefix/lib" || true

    # Se comprueba antes de moverlo al prefijo: si falta una biblioteca no
    # debe quedar un binario roto que una siguiente pasada confunda con real.
    if ! _user_cava_check_binary "$staged" "$prefix/lib"; then
        user_cava_warn "no uso el cava extraido porque le faltan bibliotecas; no toco $bindir/cava."
        rm -f "$staged"
        return 1
    fi
    mv -f "$staged" "$prefix/bin/cava" 2>/dev/null \
        || { rm -f "$staged"; return 1; }
    _user_cava_backup_existing "$bindir"
    _user_cava_write_wrapper "$bindir" "$prefix" || {
        user_cava_warn "no pude escribir el envoltorio $bindir/cava."
        return 1
    }
    user_cava_log "cava real listo en $bindir/cava -> $prefix/bin/cava"
    return 0
}

# --- Utilidades de descarga y extraccion ------------------------------------
_user_cava_download() {
    local url="$1" dest="$2"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --connect-timeout 20 --max-time 300 "$url" -o "$dest"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$dest" "$url"
    else
        return 1
    fi
}

_user_cava_tmpdir() {
    local base="${XDG_CACHE_HOME:-${HOME}/.cache}/caparazon-cava"
    mkdir -p "$base" 2>/dev/null || base="${TMPDIR:-/tmp}"
    mktemp -d "$base/cava.XXXXXX" 2>/dev/null || mktemp -d
}

_user_cava_extract() {
    local archive="$1" dest="$2" base="${1##*/}"
    case "$base" in
        *.zst)
            if command -v bsdtar >/dev/null 2>&1; then
                bsdtar -xf "$archive" -C "$dest"
            elif command -v unzstd >/dev/null 2>&1; then
                unzstd -c "$archive" | tar -xf - -C "$dest"
            elif command -v zstd >/dev/null 2>&1; then
                zstd -dc "$archive" | tar -xf - -C "$dest"
            else
                return 1
            fi
            ;;
        *.deb)
            command -v dpkg-deb >/dev/null 2>&1 || return 1
            dpkg-deb -x "$archive" "$dest"
            ;;
        *.rpm)
            if command -v bsdtar >/dev/null 2>&1 \
                && bsdtar -xf "$archive" -C "$dest" 2>/dev/null; then
                return 0
            fi
            command -v rpm2cpio >/dev/null 2>&1 || return 1
            if command -v cpio >/dev/null 2>&1; then
                (cd "$dest" && rpm2cpio "$archive" | cpio -idmu) >/dev/null 2>&1
            elif command -v bsdtar >/dev/null 2>&1; then
                rpm2cpio "$archive" | bsdtar -xf - -C "$dest" >/dev/null 2>&1
            else
                return 1
            fi
            ;;
        *.tar.gz|*.tgz|*.tar.xz|*.tar.bz2|*.tar)
            tar -xf "$archive" -C "$dest"
            ;;
        *)
            return 1
            ;;
    esac
}

# --- Metodos de instalacion -------------------------------------------------
_user_cava_install_pacman() {
    command -v pacman >/dev/null 2>&1 || return 1
    if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
        user_cava_warn "faltan curl/wget para descargar el paquete cava."
        return 1
    fi
    local tmp root url line archive failed=0
    local -a urls=()
    local -A seen=()
    tmp="$(_user_cava_tmpdir)" || return 1
    root="$tmp/root"
    mkdir -p "$tmp/pkgs" "$root"
    # pacman -Sp solo consulta e imprime URLs: no descarga ni pide root.
    while IFS= read -r line; do
        case "$line" in
            http://*|https://*)
                if [ -z "${seen[$line]:-}" ]; then
                    seen[$line]=1
                    urls+=("$line")
                fi
                ;;
        esac
    done < <(pacman -Sp cava 2>/dev/null || true)
    if [ "${#urls[@]}" -eq 0 ]; then
        user_cava_warn "pacman no devolvio paquetes para cava."
        rm -rf "$tmp"
        return 1
    fi
    for url in "${urls[@]}"; do
        archive="$tmp/pkgs/$(basename "${url%%\?*}")"
        if ! _user_cava_download "$url" "$archive"; then
            user_cava_warn "no pude descargar $(basename "${url%%\?*}")."
            failed=1
            continue
        fi
        if ! _user_cava_extract "$archive" "$root"; then
            user_cava_warn "no pude extraer $(basename "$archive")."
            failed=1
        fi
    done
    local rc=0
    if [ "$failed" = 1 ] || [ ! -x "$root/usr/bin/cava" ]; then
        user_cava_warn "faltan archivos del paquete cava (revisa la red o los repos)."
        rc=1
    else
        user_cava_install_from_root "$root" "$CAVA_PREFIX" "$CAVA_USER_BIN" || rc=$?
    fi
    rm -rf "$tmp"
    return "$rc"
}

_user_cava_install_deb() {
    command -v apt-get >/dev/null 2>&1 || command -v apt >/dev/null 2>&1 || return 1
    command -v dpkg-deb >/dev/null 2>&1 || return 1
    local tmp root deb status dep pkg failed=0
    tmp="$(_user_cava_tmpdir)" || return 1
    root="$tmp/root"
    mkdir -p "$root"
    if ! (cd "$tmp" && apt-get download cava >/dev/null 2>&1 \
            || apt download cava >/dev/null 2>&1); then
        user_cava_warn "apt no pudo descargar el paquete cava."
        rm -rf "$tmp"
        return 1
    fi
    # Dependencias directas que falten en el sistema (solo bibliotecas).
    if command -v apt-cache >/dev/null 2>&1 && command -v dpkg-query >/dev/null 2>&1; then
        while IFS= read -r dep; do
            case "$dep" in
                *"<"*|*">"*|"") continue ;;
            esac
            pkg="${dep%% *}"
            pkg="${pkg%%:*}"
            status="$(dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null || true)"
            case "$status" in
                *"install ok installed"*) continue ;;
            esac
            (cd "$tmp" && apt-get download "$dep" >/dev/null 2>&1) || true
        done < <(apt-cache depends --no-recommends --no-suggests \
            --no-conflicts --no-breaks --no-replaces --no-enhances cava 2>/dev/null \
            | sed -n 's/^[[:space:]]*Depends:[[:space:]]*//p')
    fi
    for deb in "$tmp"/*.deb; do
        [ -f "$deb" ] || continue
        dpkg-deb -x "$deb" "$root" || failed=1
    done
    local rc=0
    if [ "$failed" = 1 ] || [ ! -x "$root/usr/bin/cava" ]; then
        user_cava_warn "no pude extraer el paquete cava de Debian/Ubuntu."
        rc=1
    else
        user_cava_install_from_root "$root" "$CAVA_PREFIX" "$CAVA_USER_BIN" || rc=$?
    fi
    rm -rf "$tmp"
    return "$rc"
}

_user_cava_install_rpm() {
    command -v dnf >/dev/null 2>&1 || return 1
    local tmp root url rpmfile failed=0
    tmp="$(_user_cava_tmpdir)" || return 1
    root="$tmp/root"
    mkdir -p "$root"
    if ! dnf download --destdir "$tmp" cava >/dev/null 2>&1; then
        url="$(dnf repoquery --quiet --location cava 2>/dev/null | tail -n 1 || true)"
        if [ -z "$url" ]; then
            failed=1
        elif ! command -v curl >/dev/null 2>&1 \
            && ! command -v wget >/dev/null 2>&1; then
            failed=1
        elif ! _user_cava_download "$url" "$tmp/cava.rpm"; then
            failed=1
        fi
    fi
    rpmfile="$(find "$tmp" -maxdepth 1 -type f -name '*.rpm' 2>/dev/null | head -n 1 || true)"
    if [ "$failed" = 1 ] || [ -z "$rpmfile" ]; then
        user_cava_warn "dnf no pudo descargar el paquete cava."
        rm -rf "$tmp"
        return 1
    fi
    if ! _user_cava_extract "$rpmfile" "$root"; then
        user_cava_warn "no pude extraer el RPM de cava."
        rm -rf "$tmp"
        return 1
    fi
    local rc=0
    if [ ! -x "$root/usr/bin/cava" ]; then
        user_cava_warn "el RPM de cava no trae usr/bin/cava."
        rc=1
    else
        user_cava_install_from_root "$root" "$CAVA_PREFIX" "$CAVA_USER_BIN" || rc=$?
    fi
    rm -rf "$tmp"
    return "$rc"
}

_user_cava_install_brew() {
    command -v brew >/dev/null 2>&1 || return 1
    local prefix bin
    prefix="$(brew --prefix 2>/dev/null || true)"
    [ -n "$prefix" ] || return 1
    bin="$prefix/bin/cava"
    if [ ! -x "$bin" ]; then
        brew install -q cava >/dev/null 2>&1 || return 1
    fi
    [ -x "$bin" ] || return 1
    _user_cava_check_binary "$bin" "$prefix/lib" || return 1
    _user_cava_backup_existing "$CAVA_USER_BIN"
    _user_cava_write_wrapper "$CAVA_USER_BIN" "$prefix" || return 1
    user_cava_log "cava real listo vía Homebrew en $CAVA_USER_BIN/cava"
    return 0
}

_user_cava_source_deps_ok() {
    local tool compiler="" pc="" missing=()
    for tool in make tar; do
        command -v "$tool" >/dev/null 2>&1 || missing+=("$tool")
    done
    for tool in cc gcc clang; do
        if command -v "$tool" >/dev/null 2>&1; then
            compiler="$tool"
            break
        fi
    done
    [ -n "$compiler" ] || missing+=("cc/gcc/clang")
    if command -v pkg-config >/dev/null 2>&1; then
        pc="pkg-config"
    elif command -v pkgconf >/dev/null 2>&1; then
        pc="pkgconf"
    else
        missing+=("pkg-config/pkgconf")
    fi
    if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
        missing+=("curl/wget")
    fi
    if [ -n "$pc" ]; then
        "$pc" --exists fftw3 2>/dev/null \
            || [ -f /usr/include/fftw3.h ] \
            || missing+=("libfftw3-dev (fftw3.pc)")
        "$pc" --exists iniparser 2>/dev/null \
            || [ -f /usr/include/iniparser/iniparser.h ] \
            || [ -f /usr/include/iniparser.h ] \
            || missing+=("libiniparser-dev (iniparser.pc)")
    fi
    # Al menos un backend de captura con cabeceras de desarrollo.
    if [ ! -f /usr/include/pulse/simple.h ] \
        && [ ! -f /usr/include/alsa/asoundlib.h ] \
        && [ ! -f /usr/include/portaudio.h ] \
        && [ ! -f /usr/include/sndio.h ] \
        && [ ! -f /usr/include/jack/jack.h ]; then
        if [ -z "$pc" ] \
            || { ! "$pc" --exists libpipewire-0.3 2>/dev/null \
                && ! "$pc" --exists libpulse 2>/dev/null; }; then
            missing+=("cabeceras de audio (libpulse-dev/pipewire-0.3-dev/alsa-lib)")
        fi
    fi
    if [ "${#missing[@]}" -gt 0 ]; then
        user_cava_warn "faltan dependencias para compilar cava: ${missing[*]}"
        user_cava_warn "paquetes orientativos: Debian/Ubuntu build-essential autoconf automake libtool pkg-config libfftw3-dev libiniparser-dev libpulse-dev; Arch base-devel fftw iniparser libpulse; Fedora gcc make autoconf automake libtool pkgconf-pkg-config fftw-devel iniparser-devel pulseaudio-libs-devel."
        return 1
    fi
    return 0
}

_user_cava_install_source() {
    _user_cava_source_deps_ok || return 1
    local tmp tarball src_root jobs rc=0
    tmp="$(_user_cava_tmpdir)" || return 1
    tarball="$tmp/cava.tar.gz"
    if [ -n "${CAPARAZON_CAVA_SOURCE_TARBALL:-}" ] && [ -f "$CAPARAZON_CAVA_SOURCE_TARBALL" ]; then
        cp "$CAPARAZON_CAVA_SOURCE_TARBALL" "$tarball" 2>/dev/null || { rm -rf "$tmp"; return 1; }
    elif ! _user_cava_download "$CAVA_SOURCE_URL" "$tarball"; then
        user_cava_warn "no pude descargar el codigo de cava ($CAVA_SOURCE_URL)."
        rm -rf "$tmp"
        return 1
    fi
    mkdir -p "$tmp/src" "$CAVA_PREFIX" 2>/dev/null || { rm -rf "$tmp"; return 1; }
    if ! tar -xzf "$tarball" -C "$tmp/src" 2>/dev/null; then
        user_cava_warn "el tarball de cava no se pudo descomprimir."
        rm -rf "$tmp"
        return 1
    fi
    src_root="$(find "$tmp/src" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | head -n 1 || true)"
    if [ -z "$src_root" ]; then
        user_cava_warn "el tarball de cava no contiene una carpeta reconocible."
        rm -rf "$tmp"
        return 1
    fi
    if [ ! -x "$src_root/configure" ]; then
        for tool in autoconf automake libtoolize; do
            if ! command -v "$tool" >/dev/null 2>&1; then
                user_cava_warn "el tarball no trae configure y falta $tool para generarlo."
                rm -rf "$tmp"
                return 1
            fi
        done
        (cd "$src_root" && ./autogen.sh) >/dev/null 2>&1 \
            || { user_cava_warn "autogen.sh de cava fallo."; rm -rf "$tmp"; return 1; }
    fi
    if ! (cd "$src_root" && ./configure \
            --prefix="$CAVA_PREFIX" \
            --disable-output-sdl --disable-output-sdl-glsl \
            --disable-output-ncurses --disable-cava-font \
            --disable-input-jack --disable-input-portaudio \
            --disable-input-sndio) >/dev/null 2>&1; then
        user_cava_warn "configure de cava fallo; revisa fftw3/iniparser/backend de audio."
        rm -rf "$tmp"
        return 1
    fi
    jobs="${CAPARAZON_CAVA_JOBS:-}"
    if [ -z "$jobs" ]; then
        if command -v nproc >/dev/null 2>&1; then
            jobs="$(nproc 2>/dev/null || echo 2)"
        else
            jobs=2
        fi
    fi
    if ! (cd "$src_root" && make -j"$jobs" && make install) >/dev/null 2>&1; then
        user_cava_warn "la compilacion de cava fallo."
        rm -rf "$tmp"
        return 1
    fi
    if [ ! -x "$CAVA_PREFIX/bin/cava" ]; then
        user_cava_warn "cava compilo pero no aparecio en $CAVA_PREFIX/bin/cava."
        rm -rf "$tmp"
        return 1
    fi
    if ! _user_cava_check_binary "$CAVA_PREFIX/bin/cava" "$CAVA_PREFIX/lib"; then
        rm -f "$CAVA_PREFIX/bin/cava"
        rm -rf "$tmp"
        return 1
    fi
    _user_cava_backup_existing "$CAVA_USER_BIN"
    _user_cava_write_wrapper "$CAVA_USER_BIN" "$CAVA_PREFIX" || {
        user_cava_warn "no pude escribir el envoltorio $CAVA_USER_BIN/cava."
        rc=1
    }
    rm -rf "$tmp"
    [ "$rc" = 0 ] && user_cava_log "cava real compilado en $CAVA_USER_BIN/cava"
    return "$rc"
}

# --- Punto de entrada -------------------------------------------------------
user_cava_install() {
    local found
    if found="$(user_cava_find_real 2>/dev/null)"; then
        user_cava_log "cava real ya presente: $found"
        return 0
    fi

    if [ "${CAPARAZON_CAVA_FORCE_SOURCE:-0}" != "1" ] \
        && [ "${CAPARAZON_CAVA_SKIP_PACKAGES:-0}" != "1" ]; then
        if command -v pacman >/dev/null 2>&1; then
            _user_cava_install_pacman && return 0
        fi
        if command -v apt-get >/dev/null 2>&1 || command -v apt >/dev/null 2>&1; then
            _user_cava_install_deb && return 0
        fi
        if command -v dnf >/dev/null 2>&1; then
            _user_cava_install_rpm && return 0
        fi
        _user_cava_install_brew && return 0
    fi

    if _user_cava_install_source; then
        return 0
    fi
    if found="$(command -v cava 2>/dev/null || true)" && [ -n "$found" ]; then
        user_cava_warn "no pude instalar cava real; se conserva el cava existente en $found."
    else
        user_cava_warn "no pude instalar cava real; el espectro usara el respaldo ASCII si existe."
    fi
    return 1
}

if [ "${BASH_SOURCE[0]}" = "${0}" ]; then
    case "${1:-}" in
        --check)
            if found="$(user_cava_find_real 2>/dev/null)"; then
                printf '%s\n' "$found"
                exit 0
            fi
            user_cava_warn "no hay cava real instalado (solo shim o ninguno)."
            exit 1
            ;;
        --source)
            CAPARAZON_CAVA_FORCE_SOURCE=1 user_cava_install
            exit $?
            ;;
        "" )
            user_cava_install
            exit $?
            ;;
        *)
            printf 'Uso: %s [--check|--source]\n' "$0" >&2
            exit 2
            ;;
    esac
fi

#!/usr/bin/env bash
# Runtime de Caparazón en espacio de usuario para SteamOS.
#
# SteamOS tiene la raiz inmutable, pero su propio repositorio (extra-3.9 y
# equivalentes) ya empaqueta quickshell, matugen y las utilidades que usa la
# shell. En vez de compilar Quickshell o depender de Homebrew, este modulo
# descarga esos paquetes con `pacman -Sp` (solo consulta, sin privilegios) y extrae
# solo lo necesario bajo ~/.local/opt/caparazon-steamos y ~/.local/bin.
#
# Los envoltorios fijan LD_LIBRARY_PATH y QML_IMPORT_PATH para que quickshell
# encuentre sus librerias (cpptrace/libdwarf) y su modulo QML sin tocar /usr.
# Nada de esto desaparece al actualizar SteamOS: todo vive en $HOME.
#
# Requiere: pacman (consulta), curl o wget, bsdtar o zstd+tar y python3.

STEAMOS_RUNTIME_BIN="${HOME}/.local/bin"
STEAMOS_RUNTIME_ROOT="${HOME}/.local/opt/caparazon-steamos"
STEAMOS_RUNTIME_LIB="${STEAMOS_RUNTIME_ROOT}/lib"
STEAMOS_RUNTIME_DATA="${XDG_DATA_HOME:-${HOME}/.local/share}"
STEAMOS_RUNTIME_APPLICATIONS="${STEAMOS_RUNTIME_DATA}/applications"
STEAMOS_RUNTIME_ICONS="${STEAMOS_RUNTIME_DATA}/icons/hicolor/scalable/apps"

# Instalador de cava real en usuario (detecta shims ASCII y conserva respaldo).
# shellcheck source=/dev/null
source "${BASH_SOURCE[0]%/*}/user-cava.sh" 2>/dev/null || true

_steamos_log() { printf '[caparazon/steamos] %s\n' "$*"; }
_steamos_warn() { printf '[caparazon/steamos] aviso: %s\n' "$*" >&2; }

_steamos_extract_pkg() {
    local archive="$1" destination="$2"
    if command -v bsdtar >/dev/null 2>&1; then
        bsdtar -xf "$archive" -C "$destination"
    elif command -v unzstd >/dev/null 2>&1; then
        unzstd -c "$archive" | tar -xf - -C "$destination"
    elif command -v zstd >/dev/null 2>&1; then
        zstd -dc "$archive" | tar -xf - -C "$destination"
    else
        return 1
    fi
}

_steamos_download() {
    local url="$1" destination="$2"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --connect-timeout 20 --max-time 300 "$url" -o "$destination"
    elif command -v wget >/dev/null 2>&1; then
        wget -qO "$destination" "$url"
    else
        return 1
    fi
}

# Copia a $STEAMOS_RUNTIME_LIB los archivos que casen con los patrones.
_steamos_copy_matching() {
    local source="$1" destination="$2"
    shift 2
    local pattern match
    for pattern in "$@"; do
        for match in "$source"/$pattern; do
            [ -e "$match" ] || [ -L "$match" ] || continue
            cp -a "$match" "$destination/" 2>/dev/null || true
        done
    done
}

_steamos_write_wrapper() {
    local path="$1" binary="$2"
    cat > "$path" <<WRAP
#!/bin/sh
export LD_LIBRARY_PATH="${STEAMOS_RUNTIME_LIB}\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
exec "${binary}" "\$@"
WRAP
    chmod 755 "$path"
}

_steamos_install_quickshell() {
    local root="$1"
    [ -f "$root/usr/bin/quickshell" ] || return 1
    install -m755 "$root/usr/bin/quickshell" "$STEAMOS_RUNTIME_ROOT/bin/quickshell"
    if [ -d "$root/usr/lib/qt6/qml/Quickshell" ]; then
        rm -rf "$STEAMOS_RUNTIME_ROOT/qml/Quickshell"
        cp -a "$root/usr/lib/qt6/qml/Quickshell" \
            "$STEAMOS_RUNTIME_ROOT/qml/Quickshell"
    fi
    _steamos_copy_matching "$root/usr/lib" "$STEAMOS_RUNTIME_LIB" \
        'libcpptrace.so*' 'libdwarf.so*'
    if [ -f "$root/usr/share/applications/org.quickshell.desktop" ]; then
        install -m644 "$root/usr/share/applications/org.quickshell.desktop" \
            "$STEAMOS_RUNTIME_APPLICATIONS/org.quickshell.desktop"
    fi
    if [ -f "$root/usr/share/icons/hicolor/scalable/apps/org.quickshell.svg" ]; then
        install -m644 "$root/usr/share/icons/hicolor/scalable/apps/org.quickshell.svg" \
            "$STEAMOS_RUNTIME_ICONS/org.quickshell.svg"
    fi
    cat > "$STEAMOS_RUNTIME_BIN/quickshell" <<WRAP
#!/bin/sh
ROOT="\${HOME}/.local/opt/caparazon-steamos"
export LD_LIBRARY_PATH="\$ROOT/lib\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
export QML_IMPORT_PATH="\$ROOT/qml\${QML_IMPORT_PATH:+:\$QML_IMPORT_PATH}"
export QML2_IMPORT_PATH="\$ROOT/qml\${QML2_IMPORT_PATH:+:\$QML2_IMPORT_PATH}"
exec "\$ROOT/bin/quickshell" "\$@"
WRAP
    chmod 755 "$STEAMOS_RUNTIME_BIN/quickshell"
    ln -sf quickshell "$STEAMOS_RUNTIME_BIN/qs"
    return 0
}

_steamos_patch_mpv() {
    local binary="$1"
    command -v python3 >/dev/null 2>&1 || return 0
    python3 - "$binary" <<'PY' || true
import sys
from pathlib import Path

path = Path(sys.argv[1])
data = path.read_bytes()
legacy = b"/usr/lib/libmujs.so\x00"
replacement = b"libmujs.so\x00" + b"\x00" * (len(legacy) - len(b"libmujs.so\x00"))
if legacy in data:
    path.write_bytes(data.replace(legacy, replacement))
PY
}

_steamos_icon_pack_present() {
    local base
    for base in "${STEAMOS_RUNTIME_DATA}/icons" "${HOME}/.icons" \
        /usr/share/icons /usr/local/share/icons; do
        # Tela Circle Black Dark es el tema principal del rice; Papirus queda
        # como herencia/respaldo para iconos que Tela no traiga.
        [ -d "$base/Tela-circle-black-dark" ] && return 0
    done
    return 1
}

_steamos_install_icon_pack() {
    local root="$1" destination="${STEAMOS_RUNTIME_DATA}/icons"
    local icon_dir copied=0
    mkdir -p "$destination"
    for pattern in 'Papirus*' 'Tela-circle-black*'; do
        for icon_dir in "$root"/usr/share/icons/$pattern; do
            [ -d "$icon_dir" ] || continue
            rm -rf "${destination:?}/$(basename "$icon_dir")"
            cp -a "$icon_dir" "$destination/" || continue
            copied=1
        done
    done
    # Tela hereda de Papirus-Dark hicolor/breeze para completar huecos.
    if [ -f "$destination/Tela-circle-black-dark/index.theme" ]; then
        sed -i 's/^Inherits=.*/Inherits=Papirus-Dark,breeze-dark,hicolor,Adwaita,breeze/' \
            "$destination/Tela-circle-black-dark/index.theme"
    fi
    if [ "$copied" = 1 ] && command -v gtk-update-icon-cache >/dev/null 2>&1; then
        for icon_dir in "$destination"/Papirus* "$destination"/Tela-circle-black*; do
            [ -f "$icon_dir/index.theme" ] || continue
            gtk-update-icon-cache -q -t "$icon_dir" 2>/dev/null || true
        done
    fi
    [ "$copied" = 1 ] && {
        [ -d "$destination/Tela-circle-black-dark" ] \
            || [ -d "$destination/Papirus-Dark" ]
    }
}

_steamos_install_go() {
    local root="$1"
    local goroot="$STEAMOS_RUNTIME_ROOT/go"
    if [ -d "$root/usr/lib/go" ]; then
        rm -rf "$goroot"
        cp -a "$root/usr/lib/go" "$goroot" || return 1
    elif [ -f "$root/usr/bin/go" ]; then
        mkdir -p "$goroot/bin"
        install -m755 "$root/usr/bin/go" "$goroot/bin/go" || return 1
    else
        return 1
    fi
    [ -x "$goroot/bin/go" ] || return 1
    cat > "$STEAMOS_RUNTIME_BIN/go" <<WRAP
#!/bin/sh
ROOT="\${HOME}/.local/opt/caparazon-steamos"
export GOROOT="\$ROOT/go"
export PATH="\$ROOT/go/bin:\$PATH"
exec "\$ROOT/go/bin/go" "\$@"
WRAP
    chmod 755 "$STEAMOS_RUNTIME_BIN/go"
    "$STEAMOS_RUNTIME_BIN/go" version >/dev/null 2>&1
}

steamos_stage_runtime() {
    case ":${PATH}:" in
        *":${STEAMOS_RUNTIME_BIN}:"*) ;;
        *)
            PATH="${STEAMOS_RUNTIME_BIN}:${PATH}"
            export PATH
            ;;
    esac

    local need_quickshell=0 need_matugen=0 need_inotify=0 need_wl=0
    local need_mpv=0 need_cava=0 need_icons=0 need_go=0
    command -v quickshell >/dev/null 2>&1 || need_quickshell=1
    command -v go >/dev/null 2>&1 || need_go=1
    command -v matugen >/dev/null 2>&1 || need_matugen=1
    command -v inotifywait >/dev/null 2>&1 || need_inotify=1
    command -v wl-paste >/dev/null 2>&1 || need_wl=1
    command -v mpv >/dev/null 2>&1 || need_mpv=1
    # `command -v cava` tambien encuentra el shim Python de ~/.local/bin, que
    # no sirve para las curvas reales: solo un binario/envoltorio real cuenta.
    if declare -F user_cava_real_present >/dev/null 2>&1; then
        user_cava_real_present || need_cava=1
    else
        command -v cava >/dev/null 2>&1 || need_cava=1
    fi
    _steamos_icon_pack_present || need_icons=1

    if [ "$need_quickshell" = 0 ] && [ "$need_matugen" = 0 ] \
        && [ "$need_inotify" = 0 ] && [ "$need_wl" = 0 ] \
        && [ "$need_mpv" = 0 ] && [ "$need_cava" = 0 ] \
        && [ "$need_icons" = 0 ] && [ "$need_go" = 0 ]; then
        _steamos_log "runtime de usuario ya presente en ${STEAMOS_RUNTIME_BIN}"
        return 0
    fi

    if ! command -v pacman >/dev/null 2>&1; then
        _steamos_warn "no hay pacman: no puedo consultar los paquetes de SteamOS."
        return 1
    fi
    if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
        _steamos_warn "faltan curl/wget para descargar los paquetes de SteamOS."
        return 1
    fi

    local -a packages=()
    if [ "$need_quickshell" = 1 ]; then
        packages+=(quickshell)
    fi
    if [ "$need_matugen" = 1 ]; then
        packages+=(matugen)
    fi
    if [ "$need_inotify" = 1 ]; then
        packages+=(inotify-tools)
    fi
    if [ "$need_wl" = 1 ]; then
        packages+=(wl-clipboard)
    fi
    if [ "$need_mpv" = 1 ]; then
        packages+=(mpv)
    fi
    if [ "$need_cava" = 1 ]; then
        packages+=(cava)
    fi
    if [ "$need_icons" = 1 ]; then
        packages+=(papirus-icon-theme tela-circle-icon-theme-black)
    fi
    if [ "$need_go" = 1 ]; then
        packages+=(go)
    fi

    # pacman -Sp solo imprime URLs (sin descargar ni pedir root) e incluye
    # las dependencias que falten por instalar en el sistema.
    local -a urls=()
    local -A seen=()
    local pkg line
    for pkg in "${packages[@]}"; do
        while IFS= read -r line; do
            case "$line" in
                http://*|https://*)
                    if [ -z "${seen["$line"]:-}" ]; then
                        seen["$line"]=1
                        urls+=("$line")
                    fi
                    ;;
            esac
        done < <(pacman -Sp "$pkg" 2>/dev/null || true)
    done
    if [ "${#urls[@]}" -eq 0 ]; then
        _steamos_warn "pacman no devolvio paquetes para: ${packages[*]}"
        return 1
    fi

    _steamos_log "extrayendo paquetes de SteamOS en espacio de usuario (${packages[*]})…"
    # El temporal vive en ~/.cache (disco de /home, con espacio): SteamOS
    # puede tener /tmp en la raiz, que va justa de espacio.
    local cache_tmp tmp
    cache_tmp="${XDG_CACHE_HOME:-${HOME}/.cache}/caparazon"
    mkdir -p "$cache_tmp" 2>/dev/null || true
    tmp="$(mktemp -d "$cache_tmp/steamos-runtime.XXXXXX" 2>/dev/null || mktemp -d)" || {
        _steamos_warn "no pude crear un directorio temporal."
        return 1
    }
    mkdir -p "$tmp/pkgs" "$tmp/root"
    local failed=0 url archive
    for url in "${urls[@]}"; do
        archive="$tmp/pkgs/$(basename "${url%%\?*}")"
        if ! _steamos_download "$url" "$archive"; then
            _steamos_warn "no pude descargar $(basename "$url")"
            failed=1
            continue
        fi
        if ! _steamos_extract_pkg "$archive" "$tmp/root"; then
            _steamos_warn "no pude extraer $(basename "$url")"
            failed=1
        fi
    done
    if [ ! -d "$tmp/root/usr" ]; then
        _steamos_warn "los paquetes descargados no tienen contenido util."
        rm -rf "$tmp"
        return 1
    fi

    mkdir -p "$STEAMOS_RUNTIME_ROOT/bin" "$STEAMOS_RUNTIME_LIB" \
        "$STEAMOS_RUNTIME_ROOT/qml" "$STEAMOS_RUNTIME_BIN" \
        "$STEAMOS_RUNTIME_APPLICATIONS" "$STEAMOS_RUNTIME_ICONS"

    local root="$tmp/root"

    if [ "$need_quickshell" = 1 ]; then
        if _steamos_install_quickshell "$root"; then
            _steamos_log "quickshell listo en ${STEAMOS_RUNTIME_BIN}/quickshell"
        else
            _steamos_warn "no encontre el binario quickshell en los paquetes de SteamOS."
        fi
    fi

    if [ "$need_matugen" = 1 ]; then
        if [ -f "$root/usr/bin/matugen" ]; then
            install -m755 "$root/usr/bin/matugen" "$STEAMOS_RUNTIME_BIN/matugen"
            _steamos_log "matugen listo en ${STEAMOS_RUNTIME_BIN}/matugen"
        else
            _steamos_warn "no encontre matugen en los paquetes de SteamOS."
        fi
    fi

    if [ "$need_inotify" = 1 ]; then
        if [ -f "$root/usr/bin/inotifywait" ]; then
            install -m755 "$root/usr/bin/inotifywait" \
                "$STEAMOS_RUNTIME_ROOT/bin/inotifywait"
            _steamos_copy_matching "$root/usr/lib" "$STEAMOS_RUNTIME_LIB" \
                'libinotifytools.so*'
            _steamos_write_wrapper "$STEAMOS_RUNTIME_BIN/inotifywait" \
                "$STEAMOS_RUNTIME_ROOT/bin/inotifywait"
            _steamos_log "inotifywait listo en ${STEAMOS_RUNTIME_BIN}/inotifywait"
        else
            _steamos_warn "no encontre inotifywait en los paquetes de SteamOS."
        fi
    fi

    if [ "$need_wl" = 1 ]; then
        local tool
        for tool in wl-paste wl-copy; do
            if [ -f "$root/usr/bin/$tool" ]; then
                install -m755 "$root/usr/bin/$tool" "$STEAMOS_RUNTIME_BIN/$tool"
            fi
        done
        if [ -x "$STEAMOS_RUNTIME_BIN/wl-paste" ]; then
            _steamos_log "wl-clipboard listo en ${STEAMOS_RUNTIME_BIN}"
        else
            _steamos_warn "no encontre wl-paste en los paquetes de SteamOS."
        fi
    fi

    if [ "$need_mpv" = 1 ]; then
        if [ -f "$root/usr/bin/mpv" ]; then
            install -m755 "$root/usr/bin/mpv" "$STEAMOS_RUNTIME_ROOT/bin/mpv"
            _steamos_copy_matching "$root/usr/lib" "$STEAMOS_RUNTIME_LIB" \
                'libcdio*.so*' 'libsixel.so*' 'libXpresent.so*' \
                'libmujs.so*' 'libuchardet.so*'
            _steamos_patch_mpv "$STEAMOS_RUNTIME_ROOT/bin/mpv"
            _steamos_write_wrapper "$STEAMOS_RUNTIME_BIN/mpv" \
                "$STEAMOS_RUNTIME_ROOT/bin/mpv"
            _steamos_log "mpv listo en ${STEAMOS_RUNTIME_BIN}/mpv"
        else
            _steamos_warn "no encontre mpv en los paquetes de SteamOS."
        fi
    fi

    if [ "$need_cava" = 1 ]; then
        if [ -f "$root/usr/bin/cava" ]; then
            if declare -F user_cava_install_from_root >/dev/null 2>&1 \
                && user_cava_install_from_root "$root" \
                    "$STEAMOS_RUNTIME_ROOT" "$STEAMOS_RUNTIME_BIN"; then
                _steamos_log "cava listo en ${STEAMOS_RUNTIME_BIN}/cava"
            else
                _steamos_warn "no pude instalar cava real desde los paquetes de SteamOS; se conserva el cava previo."
            fi
        else
            _steamos_warn "no encontre cava en los paquetes de SteamOS."
        fi
    fi

    if [ "$need_icons" = 1 ]; then
        if _steamos_install_icon_pack "$root"; then
            _steamos_log "Tela Circle Black Dark + Papirus listos en ${STEAMOS_RUNTIME_DATA}/icons"
        else
            _steamos_warn "no pude extraer los temas de iconos de los paquetes de SteamOS."
        fi
    fi

    if [ "$need_go" = 1 ]; then
        if _steamos_install_go "$root"; then
            _steamos_log "Go listo en ${STEAMOS_RUNTIME_BIN}/go (para compilar el backend)"
        else
            _steamos_warn "no pude instalar Go desde los paquetes de SteamOS."
        fi
    fi

    rm -rf "$tmp"
    if [ "$failed" = 1 ]; then
        _steamos_warn "algunos paquetes no se pudieron descargar; revisa la red o los repos."
    fi
    return 0
}

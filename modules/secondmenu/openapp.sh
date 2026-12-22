#!/usr/bin/env bash
# Lanza una aplicación por su id de .desktop.
#
#   openapp.sh <desktopEntry> [args...]
#
# <desktopEntry> es el id de la entrada de escritorio ("nuvio",
# "it.mijorus.gearlever", "org.kde.dolphin") o su nombre de archivo
# ("dolphin.desktop").
#
# Por qué no vale "gio launch <id>": gio launch trata su argumento como una
# RUTA, no como un id de .desktop. Con "gio launch nuvio.desktop" busca
# ./nuvio.desktop en el directorio actual y falla con "No existe el archivo".
# Sólo funciona si se le pasa la ruta absoluta, y las entradas de Flatpak
# viven en /var/lib/flatpak/exports/share/applications, fuera de las rutas
# XDG estándar. Aquí se busca el archivo en todas las rutas de aplicaciones
# y se le pasa a gio la ruta completa.
#
# La entrada se valida antes de usarla porque el id puede venir de fuera
# (notificaciones, appId de una ventana): nada de rutas ni metacaracteres.
set -u

entry="${1:-}"
[ -n "$entry" ] || { echo "openapp: falta la entrada" >&2; exit 2; }
shift || true

# Quita cualquier prefijo de aplicación que venga de paso. La extensión
# ".desktop" no se recorta a ciegas: hay ids que la llevan dentro
# ("org.telegram.desktop" vive en "org.telegram.desktop.desktop") y
# recortarlos rompe la búsqueda; el bucle de abajo prueba las dos formas.
entry="${entry#application:}"

if [[ ! "$entry" =~ ^[A-Za-z0-9._-]+$ ]]; then
    echo "openapp: entrada inválida" >&2
    exit 2
fi

# Lanza el comando desacoplado y FUERA del cgroup del servicio de la shell:
# systemd mata por defecto todo el cgroup al reiniciarla
# (KillMode=control-group) y las apps se cerraban en cada reinicio de la
# shell. "systemd-run --scope" mueve la app a un scope propio, que
# sobrevive; sin sesión systemd de usuario se lanza a la vieja usanza.
detached() {
    if command -v systemd-run >/dev/null 2>&1 \
            && [ -n "${XDG_RUNTIME_DIR:-}" ] && [ -d "$XDG_RUNTIME_DIR/systemd" ]; then
        setsid systemd-run --user --scope --collect "$@" \
            >/dev/null 2>&1 </dev/null &
    else
        setsid "$@" >/dev/null 2>&1 </dev/null &
    fi
}

data_home="${XDG_DATA_HOME:-$HOME/.local/share}"

# Rutas donde puede vivir el .desktop, del sistema de usuario al del
# sistema. El id se prueba tal cual y, si no aparece, sin su extensión:
# cubre los ids con extensión y los de doble sufijo.
for candidate in "$entry" "${entry%.desktop}"; do
    [ -n "$candidate" ] || continue
    for dir in \
        "$data_home/applications" \
        /usr/local/share/applications \
        /usr/share/applications \
        "$data_home/flatpak/exports/share/applications" \
        /var/lib/flatpak/exports/share/applications; do
        if [ -f "$dir/$candidate.desktop" ]; then
            desktop_file="$dir/$candidate.desktop"
            # Las entradas DBusActivatable no se pueden lanzar con "gio launch":
            # ese proceso sale antes de que el bus termine de activar el
            # servicio y el Activate pendiente se pierde, así que la app queda
            # arrancada como servicio pero sin ventana (Flatseal). Con
            # "gapplication launch" se espera a que la activación complete.
            if command -v gapplication >/dev/null 2>&1 \
                    && grep -qiE '^DBusActivatable=true[[:space:]]*$' "$desktop_file"; then
                app_id="$(basename "$desktop_file" .desktop)"
                detached gapplication launch "$app_id" "$@"
            else
                # Desacoplado: hay .desktop que son AppImage y se quedan
                # colgados del padre; no queremos que el Process de QML
                # espere por ellos.
                detached gio launch "$dir/$candidate.desktop" "$@"
            fi
            exit 0
        fi
    done
done

# Sin archivo a la vista: que KDE lo resuelva por su servicio.
if command -v kstart >/dev/null 2>&1; then
    detached kstart --application "${entry%.desktop}" "$@"
    exit 0
fi

echo "openapp: no se encontró $entry.desktop" >&2
exit 1

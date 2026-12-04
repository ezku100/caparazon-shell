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

# Quita la extensión y cualquier prefijo de aplicación que venga de paso.
entry="${entry#application:}"
entry="${entry%.desktop}"

if [[ ! "$entry" =~ ^[A-Za-z0-9._-]+$ ]]; then
    echo "openapp: entrada inválida" >&2
    exit 2
fi

data_home="${XDG_DATA_HOME:-$HOME/.local/share}"

# Rutas donde puede vivir el .desktop, del sistema de usuario al del sistema.
for dir in \
    "$data_home/applications" \
    /usr/local/share/applications \
    /usr/share/applications \
    "$data_home/flatpak/exports/share/applications" \
    /var/lib/flatpak/exports/share/applications; do
    if [ -f "$dir/$entry.desktop" ]; then
        # Desacoplado: hay .desktop que son AppImage y se quedan colgados del
        # padre; no queremos que el Process de QML espere por ellos.
        setsid gio launch "$dir/$entry.desktop" "$@" >/dev/null 2>&1 </dev/null &
        exit 0
    fi
done

# Sin archivo a la vista: que KDE lo resuelva por su servicio.
if command -v kstart >/dev/null 2>&1; then
    setsid kstart --application "$entry" "$@" >/dev/null 2>&1 </dev/null &
    exit 0
fi

echo "openapp: no se encontró $entry.desktop" >&2
exit 1

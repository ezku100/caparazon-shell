#!/bin/bash
# ¿Hay commits nuevos en el remoto? Primera línea para la shell:
#   uptodate | available <n> clean | available <n> dirty | offline | norepo
# Si hay cambios locales, las líneas siguientes llevan la lista de archivos
# (una ruta por línea): la shell los señala para que el usuario identifique
# qué parche local está bloqueando la actualización.
#
# Sólo cuenta cambios en archivos rastreados: los artefactos sin seguimiento
# (__pycache__, etc.) no bloquean una actualización. Sin red no falla.
set -u

repo=${1:-}
branch=${2:-main}

if [ -z "$repo" ] || [ ! -d "$repo/.git" ]; then
    echo "norepo"
    exit 0
fi

export GIT_TERMINAL_PROMPT=0

if ! git -C "$repo" fetch --quiet origin "$branch" 2>/dev/null; then
    echo "offline"
    exit 0
fi

behind=$(git -C "$repo" rev-list --count "HEAD..origin/$branch" 2>/dev/null) || behind=0
if [ "$behind" -le 0 ] 2>/dev/null; then
    echo "uptodate"
    exit 0
fi

if [ -n "$(git -C "$repo" status --porcelain --untracked-files=no 2>/dev/null)" ]; then
    echo "available $behind dirty"
    # Quita el prefijo de estado (XY + espacio) y, en renombres, la ruta
    # origen: queda la ruta del archivo, una por línea.
    git -C "$repo" status --porcelain --untracked-files=no 2>/dev/null |
        sed 's/^...//; s/.* -> //'
else
    echo "available $behind clean"
fi

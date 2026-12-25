#!/usr/bin/env bash
# Reproduce el sonido de un evento con el tema de sonido activo de KDE.
#
#   playsound.sh <evento> [volumen]
#
# `volumen` es un porcentaje de 0 a 100; sin él suena al 100 %. La shell
# pasa el volumen elegido para las notificaciones, así se puede bajar sin
# tocar el volumen general del sistema.
#
# Los eventos usan los nombres de la especificación XDG de temas de
# sonido (dialog-warning, audio-volume-change, message-new-instant...),
# que ocean, freedesktop y oxygen instalan bajo /usr/share/sounds.
#
# El tema se lee de kdeglobals ([Sounds] Theme) en cada reproducción: es
# la clave que Plasma escribe al aplicar un tema en Preferencias, así que
# un tema recién instalado y aplicado suena sin reiniciar nada. Sin
# clave, el estándar de KDE es ocean.
#
# La resolución sigue la cascada del estándar: primero el tema activo y
# después los de reserva (freedesktop, ocean, oxygen). mpv acepta los
# .oga, .ogg y .wav que mezclan los temas.
set -u

event="${1:-}"
[ -n "$event" ] || exit 0
# El evento lo elige la shell, pero se valida igual: nada de rutas ni
# metacaracteres.
if [[ ! "$event" =~ ^[A-Za-z0-9._-]+$ ]]; then
    exit 0
fi

# Volumen opcional en porcentaje. Un valor raro no rompe el sonido: se
# vuelve al 100 %.
volume="${2:-100}"
if [[ ! "$volume" =~ ^[0-9]+$ ]]; then
    volume=100
else
    volume=$((10#$volume))
    [ "$volume" -le 100 ] || volume=100
fi

config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
theme="$(awk -F= '
    /^\[Sounds\]/ { in_sounds = 1; next }
    /^\[/ { in_sounds = 0 }
    in_sounds && $1 == "Theme" { gsub(/[[:space:]]/, "", $2); print $2; exit }
' "$config_home/kdeglobals" 2>/dev/null)"
theme="${theme:-ocean}"

data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
data_dirs="${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"

search_dirs=("$data_home")
IFS=: read -ra extra_dirs <<< "$data_dirs"
search_dirs+=("${extra_dirs[@]}")

for name in "$theme" freedesktop ocean oxygen; do
    for dir in "${search_dirs[@]}"; do
        [ -n "$dir" ] || continue
        for base in "$dir/sounds/$name/stereo" "$dir/sounds/$name"; do
            for ext in oga ogg wav flac; do
                # Los temas XDG suelen agrupar por categoría
                # (notification/, action/, alert/...); Ocean los deja planos.
                for candidate in "$base/$event.$ext" "$base"/*/"$event.$ext"; do
                    if [ -f "$candidate" ]; then
                        # Desacoplado: el sonido sigue aunque la shell muera.
                        setsid mpv --no-video --volume="$volume" --really-quiet \
                            "$candidate" >/dev/null 2>&1 </dev/null &
                        exit 0
                    fi
                done
            done
        done
    done
done

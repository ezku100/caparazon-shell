#!/usr/bin/env bash
# Clima actual con Open-Meteo (sin API key). Imprime el JSON de /forecast y lo
# cachea 15 min. Coordenadas: $XDG_CONFIG_HOME/caparazon/weather.json (o
# ~/.config/caparazon/weather.json); si faltan, se geolocaliza por IP
# (ipinfo.io) una sola vez.
CFG="${XDG_CONFIG_HOME:-$HOME/.config}/caparazon/weather.json"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/caparazon/weather.json"
mkdir -p "$(dirname "$CACHE")"

write_atomic() {
    local target="$1" content="$2"
    local dir tmp
    dir="$(dirname "$target")"
    mkdir -p "$dir" || return 1
    tmp="$(mktemp "$dir/.$(basename "$target").XXXXXX")" || return 1
    if printf '%s' "$content" > "$tmp"; then
        mv -f "$tmp" "$target"
    else
        rm -f "$tmp"
        return 1
    fi
}

now=$(date +%s)
if [ -f "$CACHE" ]; then
    mtime=$(stat -c %Y "$CACHE" 2>/dev/null || echo 0)
    if [ $((now - mtime)) -lt 900 ]; then
        cat "$CACHE"
        exit 0
    fi
fi

# Lee un valor plano del JSON sin depender de Python: cadenas entrecomilladas
# o números. El JSON de configuración/clima lo escribe este mismo script.
read_json() {
    [ -r "$1" ] || return 0
    grep -o "\"$2\"[[:space:]]*:[[:space:]]*\"[^\"]*\"" "$1" 2>/dev/null \
        | head -n 1 | sed 's/^[^:]*:[[:space:]]*"\(.*\)"$/\1/' || true
}
read_json_number() {
    [ -r "$1" ] || return 0
    grep -o "\"$2\"[[:space:]]*:[[:space:]]*-\{0,1\}[0-9][0-9.eE+-]*" "$1" 2>/dev/null \
        | head -n 1 | sed 's/^[^:]*:[[:space:]]*//' || true
}

lat=""; lon=""
if [ -f "$CFG" ]; then
    lat="$(read_json_number "$CFG" latitude)"
    lon="$(read_json_number "$CFG" longitude)"
fi

if [ -z "$lat" ] || [ -z "$lon" ]; then
    # ipinfo.io devuelve "loc": "lat,lon" y "city". Si falla, se conserva el
    # último config que hubiera.
    loc_json="$(curl -fsS --max-time 6 https://ipinfo.io/json 2>/dev/null || true)"
    if [ -n "$loc_json" ]; then
        loc="$(printf '%s' "$loc_json" | sed -n 's/.*"loc"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
        lat="${loc%%,*}"
        lon="${loc#*,}"
        city="$(printf '%s' "$loc_json" | sed -n 's/.*"city"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)"
        if [ -n "$lat" ] && [ -n "$lon" ] && [ "$lat" != "0" ] && [ "$lat" != "$loc" ]; then
            cfg_content="$(printf '{"latitude": %s, "longitude": %s, "city": "%s"}' \
                "$lat" "$lon" "$city")"
            write_atomic "$CFG" "$cfg_content"$'\n' || true
        fi
    fi
fi

[ -z "$lat" ] || [ -z "$lon" ] && exit 1

resp="$(curl -fsS --max-time 8 \
    "https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current=temperature_2m,weather_code&daily=weather_code,temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=7" \
    2>/dev/null || true)"
[ -z "$resp" ] && exit 1

write_atomic "$CACHE" "$resp" || exit 1
printf '%s' "$resp"

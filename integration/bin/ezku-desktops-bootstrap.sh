#!/usr/bin/env bash
# Arranca el puente de escritorios (demonio Go + script KWin) si falta.
# Idempotente: se puede correr en cada login sin duplicar nada.
# Caparazón Shell sólo usa KDE Plasma 6 (KWin).
DAEMON="$HOME/.local/bin/ezku-desktops-daemon"
[ -x "$DAEMON" ] || DAEMON="$(command -v ezku-desktops-daemon 2>/dev/null || true)"
SCRIPT="$HOME/.local/share/kwin/scripts/ezkudesktops/contents/code/main.js"
CACHE="$HOME/.cache/ezku-desktops.json"

# El demonio queda deliberadamente desacoplado de este script (nohup + disown)
# para sobrevivir al cierre de la sesión de autostart; systemd no lo gestiona.
if [ -n "$DAEMON" ] && [ -x "$DAEMON" ]; then
    pgrep -f "ezku-desktops-daemon" >/dev/null || {
        nohup "$DAEMON" >/tmp/ezku-desktops.log 2>&1 &
        disown
    }
fi

COMPOSITOR="$(caparazon-wm detect 2>/dev/null || echo kwin)"
if [ "$COMPOSITOR" != "kwin" ]; then
    exit 0
fi

# El caché sirve si es del arranque actual: evita esperar al demonio cuando
# ya hay estado utilizable (y no resucita ventanas de la sesión anterior).
cache_is_current() {
    [ -r "$CACHE" ] || return 1
    local boot=""
    if [ -r /proc/sys/kernel/random/boot_id ]; then
        boot="$(tr -d '[:space:]' < /proc/sys/kernel/random/boot_id)"
    fi
    if [ -z "$boot" ]; then
        return 0
    fi
    grep -Eq "\"bootId\"[[:space:]]*:[[:space:]]*\"${boot}\"" "$CACHE" 2>/dev/null
}

WAIT_SECONDS="${EZKO_DESKTOPS_BOOTSTRAP_TIMEOUT:-30}"
case "$WAIT_SECONDS" in
    ''|*[!0-9]*) WAIT_SECONDS=30 ;;
esac
deadline=$((SECONDS + WAIT_SECONDS))
while [ "$SECONDS" -lt "$deadline" ]; do
    cache_is_current && break
    # timeout evita que un qdbus6 colgado bloquee el arranque durante minutos.
    timeout 3 qdbus6 --session org.ezku.Desktops /Desktops org.ezku.Desktops.GetState >/dev/null 2>&1 && break
    cache_is_current && break
    sleep 1
done

if ! qdbus6 --session org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded ezkudesktops 2>/dev/null | grep -qi true; then
    qdbus6 --session org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$SCRIPT" ezkudesktops >/dev/null 2>&1
    qdbus6 --session org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null 2>&1
fi

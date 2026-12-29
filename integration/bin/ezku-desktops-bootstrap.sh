#!/usr/bin/env bash
# Arranca el puente de escritorios (demonio + script KWin) si falta.
# Idempotente: se puede correr en cada login sin duplicar nada.
# En niri sólo corre el demonio; el script KWin no aplica.
DAEMON="$HOME/.local/bin/ezku-desktops-daemon.py"
SCRIPT="$HOME/.local/share/kwin/scripts/ezkudesktops/contents/code/main.js"

pgrep -f "ezku-desktops-daemon.py" >/dev/null || {
    nohup python3 "$DAEMON" >/tmp/ezku-desktops.log 2>&1 &
    disown
}

COMPOSITOR="$(caparazon-wm detect 2>/dev/null || echo kwin)"
if [ "$COMPOSITOR" != "kwin" ]; then
    exit 0
fi

# El qdbus de Qt 6 se llama qdbus6 en Debian y Arch, y qdbus-qt6 en Fedora.
# Sin ninguno no hay forma de hablar con KWin: esperar al demonio no serviría.
QDBUS="$(command -v qdbus6 || command -v qdbus-qt6)" || {
    echo "ezku-desktops: falta qdbus6 (o qdbus-qt6); no se carga el script de KWin" >&2
    exit 1
}

for _ in $(seq 1 30); do
    "$QDBUS" --session org.ezku.Desktops /Desktops org.ezku.Desktops.GetState >/dev/null 2>&1 && break
    sleep 1
done

if ! "$QDBUS" --session org.kde.KWin /Scripting org.kde.kwin.Scripting.isScriptLoaded ezkudesktops 2>/dev/null | grep -qi true; then
    "$QDBUS" --session org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript "$SCRIPT" ezkudesktops >/dev/null 2>&1
    "$QDBUS" --session org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null 2>&1
fi

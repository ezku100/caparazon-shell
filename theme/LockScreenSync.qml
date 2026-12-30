pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

/*
  Mantiene actualizada la caratula de la pantalla de bloqueo.

  El greeter de Plasma 6 bloquea Image remota, file:// y data:; solo
  carga imagenes dentro del paquete shell del bloqueo. Por eso la shell
  escribe cover-<unico>.jpg ahi cada que cambia la pista del reproductor que
  suena (o el ultimo con pista). Sin musica se deja el ultimo cover.
*/
QtObject {
    id: root

    readonly property var players: Mpris.players && Mpris.players.values
        ? Mpris.players.values : []

    readonly property var player: {
        let paused = null;
        for (let i = players.length - 1; i >= 0; --i) {
            const candidate = players[i];
            if (!candidate || !candidate.trackArtUrl)
                continue;
            if (candidate.isPlaying)
                return candidate;
            if (!paused)
                paused = candidate;
        }
        return paused;
    }

    readonly property string artUrl: player ? player.trackArtUrl : ""
    property string syncedUrl: ""
    property int coverCounter: 0

    onArtUrlChanged: syncCover()
    Component.onCompleted: { syncCover(); syncSddmState(); }

    function syncCover() {
        if (!artUrl || artUrl === syncedUrl || coverProcess.running)
            return;
        syncedUrl = artUrl;
        coverCounter += 1;
        const coverName = "cover-" + Date.now() + "-" + coverCounter + ".jpg";
        coverProcess.command = ["sh", "-c",
            "url=$1; name=$2; "
            + "for d in \"$HOME/.local/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen\" "
            + "\"$HOME/.local/share/plasma/look-and-feel/org.caparazon.lockscreen/contents/lockscreen\"; do "
            + "[ -d \"$d\" ] || continue; "
            + "tmp=\"$d/.cover.tmp.jpg\"; "
            + "case \"$url\" in "
            + "file://*) cp \"${url#file://}\" \"$tmp\" 2>/dev/null ;; "
            + "http*) curl -fsSL --max-time 8 \"$url\" -o \"$tmp\" 2>/dev/null ;; "
            + "*) continue ;; esac; "
            + "if [ -s \"$tmp\" ]; then mv \"$tmp\" \"$d/$name\"; "
            + "ls -t \"$d\"/cover-*.jpg 2>/dev/null | tail -n +9 | xargs -r rm -f; "
            + "else rm -f \"$tmp\"; fi; "
            + "done",
            "sh", artUrl, coverName];
        coverProcess.running = true;
    }

    property Process coverProcess: Process {
        running: false
        onExited: root.syncCover()
    }

    // ── Estado para SDDM ────────────────────────────────────────────
    // SDDM corre como usuario sddm antes del login y no lee el home:
    // se le deja state.json (estilo + paleta) y background.jpg dentro
    // de la carpeta del tema, que el instalador deja escribible por
    // el usuario. Al cambiar estilo/acento, el proximo arranque SDDM
    // amanece con ese estilo. Si el tema no esta instalado o no hay
    // permiso, el script sale en silencio.
    property string syncedStyle: ""
    property Timer sddmTimer: Timer {
        interval: 4000
        running: true
        repeat: true
        onTriggered: root.syncSddmState()
    }

    function syncSddmState() {
        if (sddmProcess.running)
            return;
        sddmProcess.command = ["python3", "-c",
            "import json,os,re,shutil;"
            + "theme='/usr/share/sddm/themes/caparazon';"
            + "exit(0) if not os.access(theme,os.W_OK) else None;"
            + "h=os.path.expanduser('~');"
            + "st=json.load(open(h+'/.config/caparazon/style.json')).get('style','');"
            + "f=h+'/.cache/caparazon/colors-'+st+'.json';"
            + "pal=json.load(open(f)) if os.path.exists(f) else {};"
            + "state=json.dumps({'style':st,'palette':pal});"
            + "cur='';"
            + "sf=theme+'/state.json';"
            + "cur=open(sf).read() if os.path.exists(sf) else '';"
            + "open(sf+'.tmp','w').write(state) if cur!=state else None;"
            + "os.replace(sf+'.tmp',sf) if cur!=state else None;"
            + "rc=open(h+'/.config/kscreenlockerrc').read();"
            + "m=re.search(r'^Image=(.+)$',rc,re.M);"
            + "bg=m.group(1).strip() if m else '';"
            + "dst=theme+'/background.jpg';"
            + "shutil.copyfile(bg,dst+'.tmp') if bg and os.path.exists(bg) and (not os.path.exists(dst) or os.path.getmtime(bg)>os.path.getmtime(dst)) else None;"
            + "os.replace(dst+'.tmp',dst) if os.path.exists(dst+'.tmp') else None"];
        sddmProcess.running = true;
    }

    property Process sddmProcess: Process {
        running: false
    }
}

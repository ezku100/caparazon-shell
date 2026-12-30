pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

/*
  Mantiene actualizadas la caratula y la imagen de fondo de la
  pantalla de bloqueo.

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

    // Barritas del bloqueo: el greeter lee waves.json directo, asi que
    // aqui solo se mantiene vivo el sampler de espectro mientras suena
    // musica (sin musica se suelta y cava se apaga: cero trabajo).
    readonly property bool musicPlaying: player !== null && player.isPlaying
    property bool holdingFeed: false
    function syncFeed() {
        if (musicPlaying && !holdingFeed) {
            holdingFeed = true;
            SpectrumFeed.acquire();
        } else if (!musicPlaying && holdingFeed) {
            holdingFeed = false;
            SpectrumFeed.release();
        }
    }
    onMusicPlayingChanged: syncFeed()

    onArtUrlChanged: syncCover()
    Component.onCompleted: { syncCover(); syncWallpaper(); syncAvatar(); syncSddmState(); syncFeed(); }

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


    // ── Fondo de bloqueo ────────────────────────────────────────────
    // La imagen elegida en Preferencias de KDE vive en kscreenlockerrc
    // ([Greeter][Wallpaper][org.kde.image][General] Image=). El greeter
    // solo carga imagenes dentro del paquete, asi que aqui se copia
    // reducida con nombre unico (rompe la cache QML igual que el cover)
    // a overlay y look-and-feel. Un marcador .wallpaper-source guarda
    // ruta+mtime+tamano para no recopiar si no cambio; al arrancar la
    // shell tambien se revisa, por si el fondo cambio con ella apagada.
    property Timer wallpaperTimer: Timer {
        interval: 4000
        running: true
        repeat: true
        onTriggered: { root.syncWallpaper(); root.syncAvatar(); }
    }

    function syncWallpaper() {
        if (wallpaperProcess.running)
            return;
        wallpaperProcess.command = ["python3", "-c", [
            "import glob,json,os,re,shutil,time",
            "from urllib.parse import unquote,urlparse",
            "h=os.path.expanduser('~')",
            "try:",
            "    rc=open(h+'/.config/kscreenlockerrc').read()",
            "except Exception:",
            "    raise SystemExit",
            "plugin_m=re.search(r'^WallpaperPlugin=(.+)$',rc,re.M)",
            "plugin=plugin_m.group(1).strip() if plugin_m else 'org.kde.image'",
            "def cfgval(section,key):",
            "    sec=re.search(r'\\['+re.escape(section)+r'\\](.*?)(?=\\n\\[|\\Z)',rc,re.S)",
            "    if not sec: return ''",
            "    mm=re.search(r'^'+key+r'=(.+)$',sec.group(1),re.M)",
            "    return mm.group(1).strip() if mm else ''",
            "src=''",
            "slide_imgs=[]",
            "slide_interval=900",
            "if plugin=='org.kde.slideshow':",
            "    paths=[x for x in cfgval('Greeter][Wallpaper][org.kde.slideshow][General','SlidePaths').split(',') if x]",
            "    unchecked=set(x for x in cfgval('Greeter][Wallpaper][org.kde.slideshow][General','UncheckedSlides').split(',') if x)",
            "    try: slide_interval=max(10,int(cfgval('Greeter][Wallpaper][org.kde.slideshow][General','SlideInterval') or 900))",
            "    except Exception: slide_interval=900",
            "    exts=('.jpg','.jpeg','.png','.webp','.bmp')",
            "    imgs=[]",
            "    for base in paths:",
            "        base=unquote(urlparse(base).path) if base.startswith('file://') else os.path.expanduser(base)",
            "        if os.path.isfile(base) and base.lower().endswith(exts): imgs.append(base)",
            "        elif os.path.isdir(base): imgs += [f for f in glob.glob(base+'/**/*',recursive=True) if os.path.isfile(f) and f.lower().endswith(exts)]",
            "    slide_imgs=sorted(set(imgs)-unchecked)[:60]",
            "    if slide_imgs: src=slide_imgs[int(time.time()//slide_interval)%len(slide_imgs)]",
            "if not src:",
            "    raw=cfgval('Greeter][Wallpaper]['+plugin+'][General','Image') or cfgval('Greeter][Wallpaper][org.kde.image][General','Image')",
            "    src=unquote(urlparse(raw).path) if raw.startswith('file://') else raw",
            "if src and os.path.isdir(src):",
            "    cands=[f for f in glob.glob(src+'/contents/images/*')+glob.glob(src+'/images/*')+glob.glob(src+'/*') if os.path.isfile(f)]",
            "    src=max(cands,key=os.path.getsize) if cands else ''",
            "dirs=[h+'/.local/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen',",
            "      h+'/.local/share/plasma/look-and-feel/org.caparazon.lockscreen/contents/lockscreen']",
            "def save_reduced(srcf,dst):",
            "    try:",
            "        from PIL import Image",
            "        im=Image.open(srcf).convert('RGB')",
            "        im.thumbnail((1920,1080))",
            "        im.save(dst,'JPEG',quality=82)",
            "    except Exception:",
            "        shutil.copyfile(srcf,dst)",
            "# Imagen fija / actual del carrusel (respaldo y primer cuadro)",
            "if src and os.path.isfile(src):",
            "    st=os.stat(src)",
            "    sig='%s|%s|%s'%(src,int(st.st_mtime),st.st_size)",
            "    for d in dirs:",
            "        if not os.path.isdir(d): continue",
            "        marker=d+'/.wallpaper-source'",
            "        try: cur=open(marker).read().strip()",
            "        except Exception: cur=''",
            "        if cur==sig and glob.glob(d+'/wallpaper-*.jpg'): continue",
            "        name='wallpaper-%d.jpg'%int(time.time()*1000)",
            "        tmp=d+'/.wallpaper.tmp.jpg'",
            "        save_reduced(src,tmp)",
            "        if not os.path.getsize(tmp):",
            "            os.remove(tmp); continue",
            "        os.replace(tmp,d+'/'+name)",
            "        shutil.copyfile(d+'/'+name,d+'/wallpaper.jpg')",
            "        open(marker,'w').write(sig)",
            "        olds=sorted(glob.glob(d+'/wallpaper-*.jpg'),key=os.path.getmtime,reverse=True)",
            "        [os.remove(f) for f in olds[3:]]",
            "# Carrusel completo dentro del paquete: el greeter rota solo estando",
            "# bloqueado, sin depender de temporizadores de la shell.",
            "for d in dirs:",
            "    if not os.path.isdir(d): continue",
            "    marker=d+'/.slideshow-source'",
            "    manifest=d+'/slideshow.json'",
            "    if not slide_imgs:",
            "        for f in glob.glob(d+'/slide-*.jpg'): os.remove(f)",
            "        for f in (manifest,marker):",
            "            if os.path.exists(f): os.remove(f)",
            "        continue",
            "    sig=str(slide_interval)+'|'+'|'.join(",
            "        '%s|%s|%s'%(f,int(os.stat(f).st_mtime),os.stat(f).st_size)",
            "        for f in slide_imgs)",
            "    try: cur=open(marker).read().strip()",
            "    except Exception: cur=''",
            "    if cur==sig and os.path.exists(manifest): continue",
            "    for f in glob.glob(d+'/slide-*.jpg'): os.remove(f)",
            "    names=[]",
            "    for i,f in enumerate(slide_imgs):",
            "        name='slide-%03d.jpg'%i",
            "        tmp=d+'/.slide.tmp.jpg'",
            "        save_reduced(f,tmp)",
            "        if os.path.getsize(tmp):",
            "            os.replace(tmp,d+'/'+name)",
            "            names.append(name)",
            "        elif os.path.exists(tmp):",
            "            os.remove(tmp)",
            "    json.dump({'interval':slide_interval,'files':names},open(manifest,'w'))",
            "    open(marker,'w').write(sig)"
        ].join("\n")];
        wallpaperProcess.running = true;
    }

    property Process wallpaperProcess: Process {
        running: false
    }

    // ── Avatar de cuenta ────────────────────────────────────────────
    // La tarjeta de acceso usa la foto de perfil difuminada de fondo y
    // en circulito; el greeter solo carga imagenes del paquete, asi que
    // se sincroniza desde ~/.face o AccountsService con nombre unico.
    function syncAvatar() {
        if (avatarProcess.running)
            return;
        avatarProcess.command = ["python3", "-c", [
            "import glob,os,re,shutil,time",
            "h=os.path.expanduser('~')",
            "src=''",
            "icon='/var/lib/AccountsService/icons/'+os.environ.get('USER','')",
            "if os.path.isfile(icon): src=icon",
            "if not src:",
            "    try:",
            "        txt=open('/var/lib/AccountsService/users/'+os.environ.get('USER','')).read()",
            "        m=re.search(r'^Icon=(.+)$',txt,re.M)",
            "        if m and os.path.isfile(m.group(1).strip()): src=m.group(1).strip()",
            "    except Exception: pass",
            "if not src and os.path.isfile(h+'/.face'): src=h+'/.face'",
            "dirs=[h+'/.local/share/plasma/shells/org.kde.plasma.desktop/contents/lockscreen',",
            "      h+'/.local/share/plasma/look-and-feel/org.caparazon.lockscreen/contents/lockscreen']",
            "if not src:",
            "    for d in dirs:",
            "        [os.remove(f) for f in glob.glob(d+'/avatar-*.jpg')]",
            "    raise SystemExit",
            "st=os.stat(src)",
            "sig='%s|%s|%s'%(src,int(st.st_mtime),st.st_size)",
            "for d in dirs:",
            "    if not os.path.isdir(d): continue",
            "    marker=d+'/.avatar-source'",
            "    try: cur=open(marker).read().strip()",
            "    except Exception: cur=''",
            "    if cur==sig and glob.glob(d+'/avatar-*.jpg'): continue",
            "    name='avatar-%d.jpg'%int(time.time()*1000)",
            "    tmp=d+'/.avatar.tmp.jpg'",
            "    try:",
            "        from PIL import Image",
            "        im=Image.open(src).convert('RGB')",
            "        im.thumbnail((512,512))",
            "        im.save(tmp,'JPEG',quality=88)",
            "    except Exception:",
            "        shutil.copyfile(src,tmp)",
            "    if not os.path.getsize(tmp):",
            "        os.remove(tmp); continue",
            "    os.replace(tmp,d+'/'+name)",
            "    open(marker,'w').write(sig)",
            "    olds=sorted(glob.glob(d+'/avatar-*.jpg'),key=os.path.getmtime,reverse=True)",
            "    [os.remove(f) for f in olds[3:]]",
        ].join("\n")];
        avatarProcess.running = true;
    }

    property Process avatarProcess: Process {
        running: false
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

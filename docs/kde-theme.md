# Tema global de KDE Plasma 6 para Caparazón Shell

Caparazón Shell puede convivir con una sesión Plasma 6 con el mismo lenguaje
visual que la shell: **Material 3 opaco**, superficies sólidas, jerarquía por
tonos, acento lavanda `#d0bcff`, esquinas redondeadas y **sin blur** ni
transparencia en paneles, menús, diálogos ni tooltips. El paquete se instala
en el XDG del usuario (nunca con `sudo` ni tocando `/usr`, `/etc` u `/opt`) y
aparece en **Configuración del Sistema → Tema global** como **Caparazón**, con
variantes **Caparazón Claro** y **Caparazón Perla**.

Los dibujos de Plasma y Aurorae no se improvisan a mano: se materializan a
partir de los recursos completos de **Colloid KDE** (Vinceliuice,
GPL-3.0), que se conservan sin modificar en `integration/kde/upstream/colloid/`
con su licencia y trazabilidad en `SOURCE.md`. El sincronizador aplica sobre
esa base la paleta Material 3 activa de Caparazón, la variante sólida de Colloid,
los metadatos de Plasma 6 y los nombres de Caparazón. Ver
[`integration/kde/upstream/colloid/SOURCE.md`](../integration/kde/upstream/colloid/SOURCE.md).

## Filosofía

| Rasgo de Caparazón / Caparazón | Traducción a Plasma 6 |
| --- | --- |
| Material 3 opaco y tonal | `Caparazón.colors` con grupos `[Colors:*]` opacos (`R,G,B`, sin alfa) y `ColorEffects` estándar de KDE. |
| Acento lavanda `#d0bcff` | `Selection.BackgroundNormal`, `DecorationFocus`/`DecorationHover`, `ForegroundActive`/`ForegroundLink` y los SVG vía `ColorScheme-Highlight`. |
| Superficies Caparazón `#141218` / `#211f26` / `#2b2930` / `#e6e0e9` | `View` = `#141218`, `Window`/paneles = `#211f26`, `Button`/tooltip = `#2b2930`, texto = `#e6e0e9`. |
| Base Colloid completa y bien dibujada | Widgets, diálogos, iconos monócromos de applets, botones y marcos redondeados de Colloid, con su variante `solid/` aplicada como principal. |
| Sin blur ni transparencia adaptativa | `[AdaptiveTransparency] enabled=false`, `[ContrastEffect] enabled=false`, `Shadow=false`, `UseTextShadow=false` y `X-KDE-PluginInfo-blur=false`. |
| Colores que siguen al esquema activo | Los SVG usan las clases `ColorScheme-*` de KSvg; además el sincronizador reescribe los valores de respaldo de `<style id="current-color-scheme">` y los acentos fijos heredados con la paleta activa. |
| Iconos lineales Caparazón en el cromo de la shell | La shell conserva sus `LineIcon`; en KDE los iconos de applets de Colloid y los botones Aurorae aportan el juego completo de SVG. |
| Sello de marca | `contents/splash/images/caparazon.svg` reutiliza `assets/caparazon-logo.svg` (GPL-3.0, original del repo). |
| Paleta activa de la shell | `caparazon-kde-theme --sync` (backend Go) regenera `Caparazón.colors`, `desktoptheme/caparazon/`, la decoración `Caparazón`, las secciones de color de `kdeglobals` (si `ColorScheme=Caparazón`) y el tema de apps (Kvantum/GTK/Qt) desde la paleta activa de la shell. |

La tipografía de la shell (`Noto Sans Display`, `Noto Serif`, `Noto Sans CJK
JP`) no se impone a toda la sesión desde el tema global para no pisar la
configuración de fuentes del usuario; el splash usa `Noto Sans Display` con
respaldo del sistema.

## Estructura

Material fuente bajo `integration/kde/`:

```
integration/kde/
├── README.md
├── color-schemes/
│   ├── Caparazón.colors          # oscuro Material 3 (lavanda #d0bcff)
│   ├── CaparazónLight.colors     # claro Material 3
│   └── CaparazónPerla.colors     # Perla cálido (papel/tinta)
├── upstream/colloid/          # recursos originales de Colloid KDE (GPL-3.0)
│   ├── LICENSE / AUTHORS / SOURCE.md
│   ├── plasma/desktoptheme/
│   │   ├── Colloid-dark/      # tema Plasma completo (base oscura)
│   │   ├── Colloid-light/     # capa clara que se superpone a la base
│   │   └── icons/             # iconos monócromos de applets
│   └── aurorae/
│       ├── Colloid-dark-round/  # decoración redondeada oscura
│       ├── Colloid-light-round/ # decoración redondeada clara
│       └── common/              # botones de ventana (close, maximize, …)
├── look-and-feel/
│   ├── org.caparazon.shell.desktop/       # Caparazón (oscuro, tema caparazon)
│   ├── org.caparazon.shell.light.desktop/ # Caparazón Claro (tema caparazon-light)
│   └── org.caparazon.shell.perla.desktop/ # Caparazón Perla (tema caparazon-perla)
│       ├── metadata.json     # Plasma/LookAndFeel, X-Plasma-APIVersion=2
│       └── contents/
│           ├── defaults      # kdeglobals, plasmarc, kwinrc, kcminputrc, ksplashrc
│           ├── previews/preview.png
│           └── splash/Splash.qml + images/caparazon.svg
└── plasma/
    └── wallpapers/
        └── org.caparazon.shell.wallpaper/   # Plugin QML de fondo de Plasma 6
            ├── metadata.json             # KPackageStructure: Plasma/Wallpaper
            └── contents/
                ├── config/main.xml       # Path, Transition, DurationMs, KenBurns, FillMode
                └── ui/
                    ├── main.qml          # WallpaperItem + dos capas + transiciones
                    ├── MediaLayer.qml    # Imagen, GIF y vídeo silenciado en bucle
                    └── WallpaperCore.js  # Tipos, URL y plan de transición (node)
```

Los temas de Plasma y Aurorae **no se guardan generados en el repositorio**:
se construyen en la instalación a partir de `upstream/colloid/` y la paleta.
En `$XDG_DATA_HOME` (por defecto `~/.local/share`) quedan:

- `plasma/look-and-feel/org.caparazon.shell*.desktop/`
- `plasma/desktoptheme/caparazon/`, `caparazon-light/` y `caparazon-perla/`
- `aurorae/themes/Caparazón/`, `CaparazónLight/` y `CaparazónPerla/`
- `color-schemes/Caparazón*.colors`
- `plasma/wallpapers/org.caparazon.shell.wallpaper/` (plugin QML de fondo)

Cada tema Plasma instalado incluye el juego completo de Colloid (más de 100
SVG/SVGZ: `widgets/`, `dialogs/`, `icons/`, `weather/`…), con la capa
`solid/widgets` y `solid/dialogs` aplicada como principal y sin carpetas
`solid/` ni `translucent/`.

No se incluye `contents/layouts/org.kde.plasma.desktop-layout.js` a propósito:
aplicar el tema global no debe reiniciar ni sobrescribir la disposición de
paneles y escritorios del usuario.

### Cómo se materializa cada tema

1. Se copia `Colloid-dark`; para las variantes claras (Caparazón Claro, Caparazón
   Perla o una paleta activa clara) se superpone `Colloid-light`, igual que
   hace el instalador de Colloid.
2. Se copia `icons/` de Colloid dentro del tema y se aplican `solid/widgets/`
   y `solid/dialogs/` sobre `widgets/` y `dialogs/`.
3. Se recoloran todos los `.svg`/`.svgz`: los bloques
   `<style id="current-color-scheme">` con los roles Material 3 de Caparazón
   (`Text`, `Background`, `Highlight`, `View*`, `Button*`,
   `HeaderBackground`, `Frame`, `Neutral/Positive/NegativeText`) y los
   acentos fijos heredados que Colloid usaba para el azul de Breeze.
4. Se escriben `metadata.json` y `metadata.desktop` de KPackage Plasma 6
   (`KPackageStructure: Plasma/Theme`, `Id` = `caparazon`/`caparazon-light`/
   `caparazon-perla`, licencia `GPL-3.0-or-later` con autoría de Caparazón Shell y
   Colloid), `plasmarc` con transparencia adaptativa y contraste desactivados
   y `colors` con el esquema de la variante.
5. Para Aurorae se copia `Colloid-{dark,light}-round/`, se añaden los SVG de
   `common/` y se recoloran; se escribe `<Id>rc` con los colores de texto y
   pestaña de la paleta (conservando el layout redondeado de Colloid) y los
   metadatos `KWin/Aurorae` con `blur=false`.

Los SVG generados conservan las clases `ColorScheme-*` para que KSvg siga
aplicando el esquema de color activo en tiempo de ejecución; los valores de
respaldo se actualizan igualmente para que el resultado sea correcto incluso
si una versión de KSvg no sustituyera alguna clase.

### Formato real de Plasma 6 usado

Los formatos se contrastaron con Plasma 6.7.3 del host (solo lectura):

- **Tema global:** `metadata.json` con `KPackageStructure: Plasma/LookAndFeel`,
  `KPlugin.Id`, `Keywords` y `X-Plasma-APIVersion: "2"`; `contents/defaults`
  usa KConfig con grupos `[archivo][sección]`:
  `[kdeglobals][General] ColorScheme=Caparazón`, `[plasmarc][Theme] name=caparazon`,
  `[kdeglobals][Icons] Theme=Papirus-Dark`, `[kcminputrc][Mouse] cursorTheme=…`,
  `[kdeglobals][Sounds] Theme=ocean`,
  `[kwinrc][org.kde.kdecoration2] library=org.kde.kwin.aurorae` +
  `theme=__aurorae__svg__Caparazón`, y `[ksplashrc][KSplash] Theme=…`.
  Caparazón Claro usa `caparazon-light` / `__aurorae__svg__CaparazónLight` y Caparazón
  Perla `caparazon-perla` / `__aurorae__svg__CaparazónPerla`.
- **Tema Plasma:** `metadata.json` + `metadata.desktop` con
  `X-KDE-PluginInfo-Name=<id>`. Los SVG de Colloid usan 9-slice con IDs
  `topleft`, `top`, `topright`, `left`, `center`, `right`, `bottomleft`,
  `bottom`, `bottomright`, `hint-*-margin`, `hint-*-inset` y
  `mask-*`/`shadow-*`; el panel tiene `thick-center` y `hint-tile-center`.
  KSvg recolorea las clases `ColorScheme-*` con el esquema activo.
- **Menús/popups:** los menús contextuales y diálogos usan
  `dialogs/background.svgz`; los fondos de applets, `widgets/background.svgz`.
- **Aurorae:** `metadata.json` (`KWin/Aurorae`) + `metadata.desktop`
  (obligatorio para el cargador) + `decoration.svg` con prefijos
  `decoration-*` / `decoration-inactive-*`, máscara `mask-*`, sombras
  `shadow_*` y botones `close.svg`, `maximize.svg`, `minimize.svg`,
  `restore.svg`, `keepabove.svg`, `keepbelow.svg`, `alldesktops.svg` con
  estados `active-center`, `hover-center`, `pressed-center`,
  `inactive-center` y `deactivated-center`. El plugin lee `<Nombre>rc`
  (`Caparazónrc`, `CaparazónLightrc`, `CaparazónPerlarc`).
- **Foco/accento:** `Selection.BackgroundNormal` = primario y texto
  `onPrimary`; `Window/View/Button/... DecorationFocus` = primario. Todos los
  colores son opacos (`R,G,B` sin cuarto componente).

## Sincronizador `caparazon-kde-theme`

Comando Go del backend (sin `sudo` ni `systemctl` obligatorio). Se compila con
`scripts/build-backend.sh` e `install.sh` lo instala en `$BIN_DIR`. Opciones:

```sh
# Instalar los tres temas globales, temas Plasma, Aurorae y esquemas, y
# sincronizar Caparazón con la paleta activa.
caparazon-kde-theme --install --sync

# Regenerar Caparazón.colors, desktoptheme/caparazon/, la decoración Caparazón y el
# tema de apps tras cambiar de paleta/fondo en la shell.
caparazon-kde-theme --sync

# Ver la configuración efectiva (JSON) sin escribir nada.
caparazon-kde-theme --print-config

# Aplicar a la sesión: plasma-apply-lookandfeel, plasma-apply-colorscheme,
# kwriteconfig6 (si existen) y fusión atómica de kdeglobals/kwinrc/plasmarc/…
caparazon-kde-theme --apply --variant caparazon

# Simular la aplicación sin ejecutar herramientas externas (pruebas/CI).
caparazon-kde-theme --install --apply --no-apply
CAPARAZON_NO_SYSTEMCTL=1 caparazon-kde-theme --install --sync

# Desinstalar solo los archivos del tema (no toca kdeglobals ni otros ajustes).
caparazon-kde-theme --uninstall
```

Opciones adicionales: `--variant caparazon|light|perla` (paquete global y
esquema a aplicar; por defecto `caparazon`), `--palette RUTA.json` (paleta
explícita), `--style material|oled|perla|ghost|mamba-negra` y
`--palette-source accent|wallpaper`. La variante `caparazon` sigue la paleta
activa de la shell; `light` y `perla` aplican su paleta base estática para
que `kdeglobals` coincida con `CaparazónLight.colors`/`CaparazónPerla.colors`.

### Tema de apps sincronizado con la paleta activa

`--sync` (y `--install --sync`) renderiza las plantillas de
`$XDG_CONFIG_HOME/caparazon/app-theme/templates/*.tmpl` sustituyendo
`{{colors.<rol>.[dark|light].hex}}` por los roles de la paleta activa de
Caparazón (estilo `material`, `oled`, `perla`, `ghost` o `mamba-negra` y fuente
`accent` o `wallpaper`) y escribe de forma atómica:

- `~/.config/gtk-3.0/colors.css` y `~/.config/gtk-4.0/colors.css`
- `~/.config/Kvantum/matugen/matugen.kvconfig` y `matugen.svg`
- `~/.config/qt5ct/colors/matugen.conf` y `~/.config/qt6ct/colors/matugen.conf`

Así el texto (`on_surface`/`fgSurface`) usa el color de letra de la paleta
elegida y los fondos/marcos (`surface`, `surface_container_*`, `outline*`)
usan el fondo del estilo del shell, no los de un esquema Matugen distinto.
Los descriptores antiguos de Kvantum en `accent-theme` se retiran en la
instalación para que el motor externo no los sobreescriba con otra paleta.

### Resolución de la paleta activa

1. Si se pasa `--palette`, se usa ese JSON.
2. Si no, se lee `style.json` de `$XDG_CONFIG_HOME/caparazon/` o
   `~/.config/caparazon/` (los campos `style` y `paletteSource`, igual que
   `theme/ThemeStyle.qml`) y se busca:
   - `paletteSource=wallpaper` → `colors-wallpaper-<style>.json`;
   - `paletteSource=accent` → `colors.json` (material), `colors-oled.json`,
     `colors-perla.json`, `colors-ghost.json` o `colors-mamba-negra.json`.
3. Se busca en `$XDG_CACHE_HOME/caparazon/` y `~/.cache/caparazon/`, con
   respaldo a `colors.json` y a la paleta base oscura `#141218/#211f26/#2b2930`.
4. `--sync` escribe `Caparazón.colors` con las 17 claves Material 3 de la shell
   (todas opacas), deriva el resto de roles KDE sin colores ajenos a la paleta
   y mantiene contraste ≥ 4.5:1 en los pares críticos. Además reconstruye
   `desktoptheme/caparazon/` (eligiendo plantilla Colloid oscura o clara según
   la luminancia de la superficie) y la decoración `Caparazón` con esa paleta.
   Si `kdeglobals` tiene seleccionado `ColorScheme=Caparazón`, `--sync` actualiza
   también sus secciones de color (`[Colors:*]`, `[ColorEffects:*]`, `[WM]`)
   conservando el resto de claves y la selección activa: `KColorScheme` (y
   `Kirigami.Theme` en KSplashQML) lee los colores de `kdeglobals`, no del
   archivo `.colors`. Con cualquier otro esquema activo (`CaparazónLight`,
   `CaparazónPerla`, Breeze…) no se toca `kdeglobals`. Esto no invoca herramientas
   externas: `--no-apply` sigue desactivando solo la aplicación a la sesión.

Los esquemas `CaparazónLight.colors` y `CaparazónPerla.colors` se instalan con su
paleta base estática (Material 3 claro y papel cálido Perla); `--sync` no
los pisa con la paleta oscura.

### Configuración que escribe `--apply`

Con `--apply` (sin `--no-apply`/`CAPARAZON_NO_SYSTEMCTL`) se intenta, en este
orden: `plasma-apply-lookandfeel --apply org.caparazon.shell[.light|.perla].desktop`,
`plasma-apply-colorscheme Caparazón[Light|Perla]` y `kwriteconfig6` para las
claves de `kdeglobals`, `plasmarc`, `kwinrc`, `kcminputrc` y `ksplashrc`.
Después se fusionan de forma atómica esos mismos archivos en
`$XDG_CONFIG_HOME` conservando el resto de claves del usuario. `kdeglobals`
recibe el esquema completo (`[Colors:*]`, `[ColorEffects:*]`, `[WM]`,
`[General]`, `[KDE]`) más `[Icons]`, `[Sounds]` y `widgetStyle=Breeze`.
`--no-apply` (o `CAPARAZON_NO_SYSTEMCTL=1`) desactiva solo las herramientas
externas; si se pasó `--apply` sigue generando los archivos de configuración
en el XDG indicado (útil en tests con XDG temporales).

## Plugin de fondos `org.caparazon.shell.wallpaper`

`integration/kde/plasma/wallpapers/org.caparazon.shell.wallpaper/` es un plugin
QML propio para Plasma 6 (GPL-3.0-or-later, sin código de terceros ni
`QtQuick.Controls`). Se instala en
`$XDG_DATA_HOME/plasma/wallpapers/org.caparazon.shell.wallpaper/` con
`caparazon-kde-theme --install` y se borra con `--uninstall`. Su `metadata.json`
declara `KPackageStructure: Plasma/Wallpaper` y su raíz QML es un
`WallpaperItem` de `org.kde.plasma.plasmoid`.

Configuración (`contents/config/main.xml`, grupo `General`): `Path` (ruta real
del fondo), `Transition` (`fade`, `zoom` o `slide`), `DurationMs` (200–1500 ms,
300 ms por defecto como `animDuration` de Ax-Less),
`KenBurns` (zoom lento en imágenes fijas) y `FillMode` (modo de encaje de
Plasma; 2 = recorte). El plugin no expone `config.qml` propio: la selección se
gestiona desde Caparazón Shell y se aplica por D-Bus.

Comportamiento:

- **Imagen fija de respaldo**: el plugin sólo decodifica una imagen estática
  con `Image` (el fondo fijo original o el primer fotograma cacheado de un
  GIF/vídeo). No reproduce GIF/vídeo ni hace transiciones por sí mismo: el
  único motor animado y de transiciones es `WallpaperLayer.qml` en Quickshell,
  que se monta transparente encima en Plasma. Así el plugin nunca compite por
  un segundo decodificador y el escritorio nunca queda negro si la capa QML
  tarda en pintar o se remapea. No existe ya ningún modo transparente del
  plugin; una configuración vieja con `Transparent=true` se ignora y el
  sincronizador envía además `Transparent=false` para neutralizar versiones
  antiguas del plugin mientras se actualiza la sesión.
- **Cola y errores**: si el archivo de imagen falla, `Image` avisa y se ve el
  color de superficie de Plasma; la capa QML sigue cubriendo el fondo. El
  `FillMode` de Plasma (2 = recorte) se respeta.

El motor de fondos es **un solo QML**, `modules/wallpaper/WallpaperLayer.qml`,
y se monta en Plasma: dos capas
alternas con fuente propia, `Image` para fondos fijos, `AnimatedImage` para
GIF y `Video` de QtMultimedia para vídeo (el mismo camino que Ax-Less), carga
en la capa trasera, asentamiento de 120 ms y transición solapada de Ax-Less.
En Plasma el plugin `org.caparazon.shell.wallpaper` pinta siempre la imagen fija de
respaldo (el fondo o el primer fotograma); `WallpaperLayer.qml` se monta encima
con `color: "transparent"` y se dibuja en `WlrLayer.Bottom` (por encima de la
ventana del escritorio de Plasma, que se recarga al cambiar de fondo, y por
debajo de las ventanas), siempre click-through y con `exclusiveZone: -2` y
namespace `utility` (scope reconocido por KWin, excluido del `WindowHeap` del
Overview con máscara 0 y sin ser `Notification`, que KWin 6.7 deslizaría con
`slidingnotifications`; no se usa `desktop` por KWin 525792). Así no hay dos
GIFs a la vez, nunca se ve negro mientras carga la capa QML y en Overview el
shell no colapsa a la esquina. Durante el cruce la capa saliente se
congela para no decodificar dos vídeos/GIF a la vez y reducir tirones; si la
entrante no tiene fotograma todavía el timeout no la revela: la vieja sigue
visible/congelada y un temporizador de limpieza la sustituye cuando la nueva
pinta. Mientras se carga un medio animado sobre otro, se congela la frontal,
y la capa oculta no se destruye al cambiar de pantalla/escritorio: sólo se
pausa y se reanuda sin recargar. Con varios monitores sólo la pantalla
principal anima de forma continua; el resto decodifica hasta su primer
fotograma y queda congelado (evita varios decodificadores 4K en paralelo) y
se reanuda automáticamente si cambia la pantalla principal.

## Sincronizador de fondos `caparazon-kde-wallpaper`

Comando Go que lleva el fondo elegido en Caparazón Shell a KDE Plasma 6:

```sh
# Leer wallpaper.json y aplicarlo a todos los escritorios de Plasma.
caparazon-kde-wallpaper

# Valores explícitos (es lo que usa WallpaperSettings.qml).
caparazon-kde-wallpaper --path ~/Pictures/fondo.png \
    --transition zoom --duration-ms 900 --ken-burns=1

# Ver el script de evaluateScript sin llamar a D-Bus.
caparazon-kde-wallpaper --path ~/Pictures/fondo.png --print-script
```

- **Disparo desde la shell**: `theme/WallpaperSettings.qml` ejecuta el binario
  con `Process` (con un pequeño debounce) cuando el motor está activo y cambia
  `current`, `enabled`, `transition`, `transitionMs` o `kenBurns`, y también al
  cargar si ya estaba activo. Hay estado discreto (`kdeSyncRunning`,
  `kdeSyncError`) que el panel muestra sin bloquear la UI. Apagar el motor o
  `clearToKde()` **no** llama al sincronizador: deja de gestionar el fondo de
  KDE sin pisar lo que el usuario tenga en Plasma.
- **Sólo en Plasma**: si `XDG_CURRENT_DESKTOP`/`XDG_SESSION_DESKTOP` no indican
  KDE/Plasma ni `KDE_FULL_SESSION` está activo, termina sin llamar a D-Bus.
- **Aplicación idempotente**: llama a
  `org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript` con un
  script ES5 que recorre `desktops()` (y `activities()`/`desktopsForActivity`
  cuando existen) y escribe `wallpaperPlugin`, `currentConfigGroup =
  ["Wallpaper", <plugin>, "General"]` y las claves con `writeConfig` +
  `reloadConfig`. Usa `qdbus6`, `gdbus` o `dbus-send` en ese orden según estén
  disponibles y prueba el siguiente si uno falla. No usa `sudo`/`systemctl`.
- **Pantalla de bloqueo**: tras aplicar el fondo a Plasma, actualiza
  `~/.config/kscreenlockerrc` (`[Greeter] WallpaperPlugin=org.kde.image` y
  `[Greeter][Wallpaper][org.kde.image][General]`) para que el greeter de
  kscreenlocker muestre la misma imagen que el fondo elegido. Conserva las
  demás secciones y claves del archivo y sus permisos. Las imágenes usan su
  ruta original; los GIF conservan su animación (`ForceImageAnimation=true`);
  los vídeos usan el primer fotograma extraído como respaldo fijo. Los modos
  `--print-script` y `--dry-run` no escriben esta configuración.
- **Plugin propio → respaldo fijo**: con `org.caparazon.shell.wallpaper`
  instalado, el sincronizador le pasa la ruta original si es imagen o el
  primer fotograma cacheado si es GIF/vídeo (y `Transparent=false` para
  neutralizar plugins antiguos); el plugin pinta ese respaldo y el motor QML
  `WallpaperLayer.qml` de la shell dibuja encima la imagen, el GIF o el vídeo
  real y hace la transición. Un solo decodificador animado (`WallpaperLayer`)
  y nunca fondo negro si la capa tarda en mapear. Si falla la extracción del
  fotograma se reutiliza el fotograma o miniatura cacheado del mismo fondo o
  el último válido.
- **Fallback sin plugin → primer fotograma fijo**: si el plugin de Caparazón no
  está en `$XDG_DATA_HOME` ni en `$XDG_DATA_DIRS`, un GIF o vídeo no se manda
  a `org.kde.image` (no queremos un segundo GIF ni un vídeo sin reproductor):
  el sincronizador llama a `caparazon-wallpaper frame` para extraer y cachear
  por ruta/mtime/tamaño en `$XDG_CACHE_HOME/caparazon/wallpapers/frames/` una
  imagen PNG (GIF) o JPEG de alta calidad (vídeo) con el **primer fotograma**,
  y aplica esa imagen fija con `Image`, `FillMode`, `PreviewImage=null` y
  `ForceImageAnimation=false`. Si `ffmpeg` falta o falla, devuelve error y no
  cambia el fondo de KDE.
- **Variables de entorno**: `CAPARAZON_NO_KDE_WALLPAPER=1` desactiva cualquier
  contacto con Plasma; `CAPARAZON_NO_SYSTEMCTL=1` sigue afectando sólo a
  `caparazon-kde-theme`. `PATH` decide qué herramientas D-Bus se usan (útil en
  pruebas con binarios falsos).

## Integración con `install.sh`

`./install.sh` compila el backend Go e instala `caparazon-kde-theme` en
`$BIN_DIR`; después ejecuta `caparazon-kde-theme --install --sync --no-apply`
durante la instalación. Además copia `integration/kde/` dentro de la shell
instalada para que el tema pueda resincronizarse después:

```sh
caparazon-kde-theme --print-config
caparazon-kde-theme --sync             # tras cambiar la paleta del shell
caparazon-kde-theme --apply            # aplica Caparazón en la sesión Plasma
caparazon-kde-theme --apply --variant light
```

`--install --sync --no-apply` instala y sincroniza sin modificar la selección
de tema activa del usuario; aplicarlo se deja a `--apply` o a Configuración
del Sistema → Tema global → **Caparazón**. Tras registrar las paletas
`accent-theme`, `install.sh` vuelve a ejecutar `caparazon-kde-theme --sync
--no-apply` para materializar KDE y el tema de apps con la paleta activa.
`./install.sh desinstalar` llama a `--uninstall` y elimina
`caparazon-kde-theme`.

## Fallbacks

- **Origen Colloid:** si faltara `integration/kde/upstream/colloid/`, el
  sincronizador falla con un error legible y no escribe un tema a medias. La
  instalación de `./install.sh` copia `integration/kde/` completo (incluido
  `upstream/colloid/`) dentro de la shell instalada para que
  `caparazon-kde-theme --sync` funcione después.
- **Iconos:** el `defaults` estático referencia `Papirus-Dark` (oscuro) y
  `Papirus` (claro/Perla). Al instalar, el script detecta qué hay realmente
  en `$XDG_DATA_HOME`, `~/.local/share`, `~/.icons`, `$XDG_DATA_DIRS` y
  `/usr/share` y escribe en la copia instalada el primer candidato presente:
  - oscuro: `Papirus-Dark` → `Papirus` → `breeze-dark` → `breeze` → `Adwaita` → `hicolor`;
  - claro/Perla: `Papirus` → `Papirus-Light` → `breeze` → `breeze-dark` → `Adwaita` → `hicolor`;
  - último recurso: `breeze`.
  No se copian assets de Papirus ni de terceros; solo se referencia el tema
  instalado por el usuario.
- **Punteros:** `breeze_cursors` (incluido con Plasma) → `Adwaita` → `breeze`
  → `WhiteSur-cursors`; último recurso `breeze_cursors`.
- **Sonidos:** `ocean` (incluido en Plasma/Breeze) → `oxygen` → `freedesktop`
  → `breeze`; último recurso `ocean`. Si no hay tema de sonidos, KDE ignora
  el valor sin romper nada.
- **Tema Plasma y widgets no cubiertos:** Colloid ya incluye el juego estándar
  de Plasma; si un widget o versión futura pide un SVG ausente, Plasma aplica
  el fallback normal al tema `default` del sistema.
- **Color dinámico:** los SVG usan clases `ColorScheme-*` con
  `fill="currentColor"` y un bloque `<style id="current-color-scheme">` con
  los valores de la paleta Caparazón como respaldo. Plasma/KSvg sustituye esos
  colores con el esquema activo; si una versión concreta no sustituyera
  alguna clase, el archivo sigue viéndose con la paleta correcta.
- **Aurorae:** si KWin no puede cargar `decoration.svg` o el paquete, la
  decoración vuelve a Breeze; el tema global sigue aplicando colores, Plasma,
  iconos y splash. Los tres temas Aurorae son independientes de Breeze.
- **Splash:** si `ksplashrc` no encuentra el tema, Plasma usa el splash por
  defecto; `Splash.qml` sólo importa `QtQuick` y `org.kde.kirigami` (presente
  en Plasma 6) y toma sus colores de `Kirigami.Theme`, alimentado por
  `kdeglobals`/`Caparazón.colors`. Al terminar cualquier extracción de paleta de
  fondo, `WallpaperSettings` ejecuta `caparazon-kde-theme --sync --no-apply` con
  `--palette-source wallpaper` y el `--style` activo; si el motor está apagado
  o no pinta colores, sincroniza con `--palette-source accent`. Al volver a
  pulsar un estilo o cambiar la fuente efectiva también se resincroniza, y el
  script refresca las secciones de color de `kdeglobals` igual que
  `Caparazón.colors`: así el splash del siguiente arranque usa el color del último
  wallpaper y del estilo activos. La entrada dura 120 ms, el giro 900 ms y la
  barra de progreso 100 ms; el sello SVG se carga sin espera asíncrona y el
  anillo empieza a girar desde el primer fotograma.
- **Estilo de aplicaciones:** Plasma usa su tema de widgets; si el usuario
  tiene Kvantum/GTK/Qt configurado, `caparazon-kde-theme --sync` actualiza sus
  plantillas con la paleta activa de la shell para que texto y marcos
  coincidan con el estilo elegido (OLED, material, Perla, Mamba…).
- **Fondos en Plasma:** el motor de la shell (`WallpaperLayer.qml`) dibuja en
  Plasma con `color: "transparent"` y el plugin de Caparazón pinta
  debajo la imagen fija o el primer fotograma del GIF/vídeo como respaldo; sin
  el plugin, el sincronizador cae a `org.kde.image` con ese mismo fotograma
  fijo. Si `plasmashell` no responde, no hay sesión Plasma o falla la
  extracción del fotograma, no se toca nada y la shell muestra el error
  discreto en el panel.

Variables de entorno para forzar la detección: `CAPARAZON_KDE_ICON_THEME`,
`CAPARAZON_KDE_CURSOR_THEME`, `CAPARAZON_KDE_SOUND_THEME` y
`CAPARAZON_KDE_SOURCE` (directorio fuente alternativo de `integration/kde`).

## Verificación y límites

`tests/test_kde_theme.py` valida sin arrancar Plasmashell:

- estructura, metadatos y `defaults` de los tres temas globales;
- que los esquemas `.colors` tienen grupos y claves KDE completos, todos los
  colores opacos, los tokens Caparazón esperados y contraste WCAG de los pares
  principales (oscuro, claro y Perla);
- que los temas Plasma materializados desde Colloid son XML válido, incluyen
  el juego completo de widgets, usan la variante sólida, conservan IDs/hints
  y se recolorean con la paleta de cada variante (sin azules heredados de
  Breeze);
- que las tres decoraciones Aurorae materializadas desde Colloid tienen
  metadatos Plasma 6, rc con colores de la paleta, marco redondeado completo
  y botones SVG con todos sus estados;
- que el binario Go compila, instala/sincroniza/desinstala en XDG temporales,
  regenera `.colors`, SVG, `kdeglobals` y el tema de apps desde una paleta
  activa y no ejecuta herramientas externas con
  `--no-apply`/`CAPARAZON_NO_SYSTEMCTL=1`;
- que los archivos propios de Caparazón no introducen hex ajenos y que Colloid
  conserva su licencia GPL-3.0 y procedencia;
- el plugin `org.caparazon.shell.wallpaper` (metadatos, configuración, raíz
  `WallpaperItem`, dos capas, transiciones solapadas sin hueco, 120 ms/3 s, imagen/GIF/
  vídeo, sin `QtQuick.Controls`) y su instalación/desinstalación;
- el sincronizador `caparazon-kde-wallpaper` con binarios falsos de `qdbus6`/
  `gdbus`/`dbus-send` y `ffmpeg` en `tests/test_wallpaper_kde.py` (parámetros,
  ruta real, primer fotograma cacheado para GIF/vídeo tanto en el plugin como
  en el fallback a `org.kde.image`, omisión fuera de Plasma o con la variable
  de desactivación y sincronización de `kscreenlockerrc` con la misma imagen,
  conservando el resto del archivo y sin escribirla en `--print-script`,
  `--dry-run` ni ejecuciones fallidas).

Limitaciones conocidas:

- La carga visual final en Plasmashell/KWin real se comprueba en la sesión
  del usuario; las pruebas automáticas no arrancan Plasma. Al cambiar de
  paleta con `--sync` puede ser necesario reiniciar Plasmashell o volver a
  seleccionar el tema para que KSvg descarte su caché de SVG.
- El plugin de fondos sólo pinta una imagen fija de respaldo; GIF y vídeo los
  decodifica `WallpaperLayer.qml` con `QtMultimedia`. En Plasma el plugin sólo
  se aplica en la sesión activa del usuario (`evaluateScript`), sin tocar
  configuraciones de otras cuentas.
- La sustitución dinámica de `ColorScheme-*` dentro de los SVG depende de
  KSvg; el esquema de color de apps Qt/KDE sigue siempre a `Caparazón.colors`.
- Los SVG de Colloid se distribuyen bajo GPL-3.0 y se conservan en
  `integration/kde/upstream/colloid/`; cualquier cambio en Caparazón debe
  mantener esa licencia y atribución.
- El splash no reproduce animaciones complejas ni vídeo; solo un fundido de
  entrada, un anillo de acento con rotación lenta y el emblema de la concha.

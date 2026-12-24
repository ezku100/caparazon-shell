# Tema KDE Plasma 6 de Caparazón

Contenido fuente del tema global **Caparazón** para Plasma 6. La guía completa
(arquitectura, materialización desde Colloid, paleta dinámica, fallbacks y
límites) está en [`docs/kde-theme.md`](../../docs/kde-theme.md).

Los temas Plasma y Aurorae se construyen al instalar a partir de
[`upstream/colloid/`](upstream/colloid/) (Colloid KDE de Vinceliuice,
GPL-3.0; ver `SOURCE.md`, `LICENSE` y `AUTHORS`): se aplica la variante
sólida, la paleta Material 3 de Caparazón y los metadatos Plasma 6. Los archivos
originales de Colloid se conservan sin modificar como trazabilidad.

Resumen de instalación (sin `sudo`, todo en `$XDG_DATA_HOME`):

```sh
caparazon-kde-theme --install --sync --no-apply
caparazon-kde-theme --print-config
# Aplicar cuando se quiera (Configuración del Sistema → Tema global → Caparazón
# o con las herramientas estándar de Plasma):
caparazon-kde-theme --apply --variant caparazon
```

Fallbacks si Papirus no está: el sincronizador parchea la copia instalada de
`contents/defaults` y elige por orden `Papirus-Dark` → `Papirus` →
`breeze-dark` → `breeze` → `Adwaita` → `hicolor` (oscuro) y `Papirus` →
`Papirus-Light` → `breeze` → `breeze-dark` → `Adwaita` → `hicolor`
(claro/Perla). Punteros: `breeze_cursors` → `Adwaita`; sonidos: `ocean` →
`oxygen` → `freedesktop`. No se copian iconos, punteros ni sonidos de
terceros.

Archivos principales:

- `look-and-feel/org.caparazon.shell*.desktop/`: temas globales Caparazón, Caparazón
  Claro y Caparazón Perla con `contents/defaults`, splash propio (sello de marca) y
  vista previa.
- `upstream/colloid/`: recursos completos de Colloid KDE (tema Plasma,
  iconos de applets y decoración Aurorae redondeada) con su licencia GPL-3.0.
- `color-schemes/Caparazón*.colors`: esquemas Material 3 opacos; `--sync`
  actualiza `Caparazón.colors` desde la paleta activa de la shell.
- `plasma/wallpapers/org.caparazon.shell.wallpaper/`: plugin QML propio de fondo
  para Plasma 6. Pinta siempre una imagen fija de respaldo (el fondo fijo o el
  primer fotograma cacheado de GIF/vídeo) bajo la capa QML `WallpaperLayer.qml`,
  que es el único motor animado y de transiciones; `contents/config/main.xml`
  define `Path`, `Transition`, `DurationMs`, `KenBurns` y `FillMode`. Se
  instala en `$XDG_DATA_HOME/plasma/wallpapers/org.caparazon.shell.wallpaper/`
  con `caparazon-kde-theme --install` y se borra con `--uninstall`; no usa
  `QtQuick.Controls` ni código de terceros.

En `$XDG_DATA_HOME` se instalan `desktoptheme/caparazon`, `caparazon-light` y
`caparazon-perla`, las decoraciones Aurorae `Caparazón`, `CaparazónLight` y
`CaparazónPerla`, los tres temas globales, los esquemas y el plugin de fondos.

El fondo elegido en Caparazón Shell se lleva a Plasma con
`caparazon-kde-wallpaper` (desde `theme/WallpaperSettings.qml` o a mano):
aplica `org.caparazon.shell.wallpaper` por `org.kde.PlasmaShell.evaluateScript`
usando `qdbus6`/`gdbus`/`dbus-send`, o cae a `org.kde.image` si el plugin no
está instalado. No escribe archivos ni actúa fuera de una sesión Plasma.

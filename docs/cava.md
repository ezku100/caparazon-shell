# Cava: instalación de usuario y calibración del espectro

Caparazón usa `caparazon-spectrumfeed` (backend Go) para arrancar `cava -p <conf>` y
publicar 128 bandas en `waves.json` (`~/.cache/caparazon/waves.json`). El
resto de la cadena (`theme/SpectrumFeed.qml`, `modules/music/Spectrum.qml`,
`SpectrumMath.js` y `modules/music/visualizer/VisualizerFeed.qml`) lee ese
archivo.

En SteamOS/Steam Deck el paquete `cava` no viene en la imagen. Un shim Python
en `~/.local/bin/cava` que escribe líneas ASCII `v;v;...` (0..100) sirve como
respaldo, pero las curvas correctas salen de un `cava` real: su salida raw
de 8 bits es la que traduce el sampler.

## Requisitos

- `curl` o `wget` para descargar (el resto del backend es Go).
- Herramienta de extracción según la distro: `bsdtar`/`zstd`+`tar` para
  paquetes de Arch/SteamOS, `dpkg-deb` en Debian/Ubuntu, `rpm2cpio`/`cpio`
  o `bsdtar` en Fedora.
- Si hay que compilar desde fuente: `make`, `tar`, compilador C
  (`cc`/`gcc`/`clang`), `pkg-config`/`pkgconf`, cabeceras de `fftw3` y
  `iniparser`, y las cabeceras de al menos un backend de captura
  (`libpulse-dev`, `pipewire-0.3-dev`, `alsa-lib`…). En SteamOS no hay
  compilador ni cabeceras de serie, así que esa vía no es la habitual: allí
  se extrae el paquete del propio repositorio.
- No hace falta `sudo` ni escribir en `/usr`: todo vive en `$HOME`.

## Instalación de usuario

El script `packaging/user-cava.sh` instala el binario real en
`~/.local/opt/cava/bin/cava` (con sus bibliotecas en
`~/.local/opt/cava/lib`) y deja un envoltorio en `~/.local/bin/cava` que fija
`LD_LIBRARY_PATH`. Si ya había un shim o un cava de usuario, se conserva como
`~/.local/bin/cava.shim`; si la instalación falla, no se toca el cava
existente.

```sh
# SteamOS, Arch, Debian/Ubuntu o Fedora (sin privilegios)
bash packaging/user-cava.sh

# Solo comprobar qué cava real hay
bash packaging/user-cava.sh --check

# Forzar compilación desde el tarball oficial aunque haya paquetes
bash packaging/user-cava.sh --source
```

Orden de intentos:

1. Paquete de la distro extraído en usuario:
   - **SteamOS/Arch**: `pacman -Sp cava` (solo consulta, sin root) y descarga
     de las URLs con `curl`/`wget` a un temporal en `~/.cache`.
   - **Debian/Ubuntu**: `apt-get download cava` y sus dependencias directas
     que falten, extraídas con `dpkg-deb -x`.
   - **Fedora**: `dnf download cava` (o `dnf repoquery --location`) y
     extracción del RPM.
2. Homebrew si ya está disponible (`brew install cava`).
3. Compilación del tarball oficial (`CAPARAZON_CAVA_VERSION=1.0.0`) en
   `~/.local/opt/cava` con configuración mínima para salida `raw`
   (`--disable-output-sdl*`, `--disable-output-ncurses`, etc.).

En SteamOS el instalador ya conecta este mecanismo a través de
`packaging/user-bootstrap.sh` → `packaging/steamos-runtime.sh` (que usa
`user_cava_install_from_root` con los paquetes que ya descarga para
Quickshell y el resto del runtime) y, si la extracción falla, intenta la
compilación con `user_cava_install`. El shim ASCII se detecta como **no
real** (`user_cava_real_present`): antes `command -v cava` lo daba por bueno
y nunca se instalaba el binario de verdad.

Variables útiles: `CAPARAZON_CAVA_PREFIX`, `CAPARAZON_CAVA_BIN_DIR`,
`CAPARAZON_CAVA_VERSION`, `CAPARAZON_CAVA_SOURCE_URL`,
`CAPARAZON_CAVA_FORCE_SOURCE=1` y `CAPARAZON_CAVA_SKIP_PACKAGES=1`.

## Calibración del espectro

`cava_config()` escribe la configuración que consume el sampler:

- `bars = 128`, `framerate = 30`, `sleep_timer = 3`, salida `raw`,
  `data_format = binary`, `bit_format = 8bit`, `channels = mono`,
  `mono_option = average`, `raw_target = <datadir>/cava.fifo`.
- `autosens = 1` (cava necesita su AGC para aprovechar el rango 0..255 con
  cualquier volumen; sin él la salida cruda es demasiado pequeña) y cortes
  de frecuencia `40..16000 Hz` para que las 128 bandas cubran música real.
- `noise_reduction = 40` en `[smoothing]` para que el suavizado de cava no se
  sume al del visualizador y las barras lleguen a tiempo.

El sampler aplica la misma normalización a las dos fuentes:

- **cava real**: bytes 0..255 leídos del FIFO en frames completos de 128.
- **shim ASCII**: líneas `v;v;...` en 0..100 convertidas linealmente a
  0..255; si el shim publica menos de 128 bandas se interpola a todo el ancho
  (no se rellenan ceros) y si publica más se promedian grupos.

`normalize()` lleva el pico de cada frame a 255 contra una referencia lenta
que se conserva entre frames y se reinicia en silencio (`NOISE_FLOOR = 6`):
así el volumen bajo y las canciones flojas llenan el espectro sin amplificar
ruido ni pegar tirones cuando entra un golpe. Las dos vías publican el mismo
rango 0..255 en `waves.json`, por lo que `SpectrumMath.js` y
`VisualizerFeed.qml` no necesitan distinguirlas.

## Verificación

Con música sonando (el monitor del sink por defecto es la fuente de cava):

```sh
# 1) Debe ser un binario real (ELF) o el envoltorio de Caparazón, no el shim.
file ~/.local/bin/cava
~/.local/bin/cava -v

# 2) Prueba rápida de cava real con salida por stdout (0..255 en bruto).
mkdir -p /tmp/cava-prueba
sed 's#^raw_target = .*#raw_target = /dev/stdout#' \
    ~/.cache/caparazon/cava.conf > /tmp/cava-prueba/cava.conf
cava -p /tmp/cava-prueba/cava.conf | head -c 256 | od -An -tu1

# 3) Ver el archivo que consume la shell (debe haber 128 enteros y picos ya
#    normalizados cuando hay música).
python3 - <<'PY'
import json, pathlib
d = json.loads(pathlib.Path.home().joinpath(
    ".cache/caparazon/waves.json").read_text())
spec = d["spec"]
print(len(spec), min(spec), max(spec))
PY

# 4) Si algo se rompe, restaurar el shim anterior:
mv ~/.local/bin/cava.shim ~/.local/bin/cava
```

El archivo de configuración y el FIFO se regeneran en
`~/.cache/caparazon/` cada vez que arranca `caparazon-spectrumfeed`.

## Límites

- No hay binario oficial de Linux publicado como estático: la vía fiable sin
  root es extraer el paquete de la distro o compilar con cabeceras de
  desarrollo. Sin red o sin paquetes disponibles no se puede instalar.
- El binario extraído depende de la ABI de las bibliotecas del host; las
  bibliotecas que faltan se copian al prefijo de usuario, pero una
  actualización grande del sistema puede requerir repetir la instalación.
- En SteamOS no se toca `/usr` ni se desactiva `steamos-readonly`; si el
  repositorio de SteamOS no trae `cava` (o cambia), quedan el respaldo shim y
  la compilación si hubiera toolchain.
- Cava captura el monitor del sink por defecto con el backend que detecte
  (pipewire/pulse/…); no aísla una app concreta y el shim ASCII no es un
  reemplazo equivalente (escala logarítmica y 0..100). El perfil de audio
  debe ser el del sistema; si no se mueven las barras, comprobar que hay
  audio en el monitor y que `cava -p ...` imprime valores.
- El análisis va a 30 fps y comparte sampler con el modo compacto y el
  visualizador; el suavizado posterior de `SpectrumMath.js` y del motor no
  aumenta la tasa de análisis.

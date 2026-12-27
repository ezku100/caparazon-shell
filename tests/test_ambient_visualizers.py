"""Contrato de los visualizadores de fondo ambientales.

Oleaje, LED, Aurora, Brasas, Destellos y Segmentos son los estilos
"ambientales" del fondo: cada uno lee el espectro a través de LevelsSource
(que a su vez usa el sampler compartido SpectrumFeed) y se dibuja en GPU
con ShaderEffect + shaders .qsb. No leen waves.json por su cuenta ni tocan
Spectrum.qml.

Reparto actual:
- Oleaje, Aurora, LED y Segmentos: un único ShaderEffect a toda la franja.
  LED y Segmentos reciben sus niveles por una textura de datos diminuta
  (128×2 / 128×1) hecha con rectángulos de 1 px y ShaderEffectSource.
- Brasas y Destellos: la CPU simula las partículas y cada una es un sprite
  ShaderEffect pequeño (sólo se paga el área de la partícula).
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
MUSIC = REPOSITORY_ROOT / "modules" / "music"
LEVELS_SOURCE = MUSIC / "LevelsSource.qml"
DESKTOP_VISUALIZER = MUSIC / "DesktopVisualizer.qml"
DESIGN_PANEL = (
    REPOSITORY_ROOT / "modules" / "secondmenu" / "DesignPanel.qml"
)

AMBIENT = {
    "swell": MUSIC / "SwellVisualizer.qml",
    "segments": MUSIC / "SegmentsVisualizer.qml",
    "led": MUSIC / "LedVisualizer.qml",
    "aurora": MUSIC / "AuroraVisualizer.qml",
    "embers": MUSIC / "EmbersVisualizer.qml",
    "sparkles": MUSIC / "SparklesVisualizer.qml",
    "rain": MUSIC / "RainVisualizer.qml",
    "scope": MUSIC / "ScopeVisualizer.qml",
    "lava": MUSIC / "LavaVisualizer.qml",
    "retrowave": MUSIC / "RetrowaveVisualizer.qml",
}

# Pares de shaders fuente que cada visualizador referencia en QML.
SHADERS = {
    "swell": ("swell.vert", "swell.frag"),
    "aurora": ("aurora.vert", "aurora.frag"),
    "led": ("led.vert", "led.frag"),
    "segments": ("segments.vert", "segments.frag"),
    "embers": ("ember.vert", "ember.frag"),
    "sparkles": ("sparkle.vert", "sparkle.frag"),
    "rain": ("rain.vert", "rain.frag"),
    "scope": ("scope.vert", "scope.frag"),
    "lava": ("lava.vert", "lava.frag"),
    "retrowave": ("retrowave.vert", "retrowave.frag"),
}


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_the_shared_levels_source_reads_the_sampler() -> None:
    source = contents(LEVELS_SOURCE)

    assert "waves.json" in source
    assert "SpectrumFeed.acquire()" in source
    assert "SpectrumFeed.release()" in source
    assert "property bool active: false" in source
    assert "property bool playing: false" in source
    assert "property list<real> levels: []" in source
    assert "SpectrumMath.nextLevels(" in source


def test_each_ambient_visualizer_is_gpu_only_and_uses_the_shared_source() -> None:
    for key, path in AMBIENT.items():
        body = contents(path)
        assert "LevelsSource {" in body, key
        # No leen el sampler por su cuenta: pasan por LevelsSource.
        assert "waves.json" not in body, key
        assert "SpectrumFeed" not in body, key
        assert "property bool active: false" in body, key
        assert "property bool playing: false" in body, key
        # Ninguno vuelve a pintar en CPU con Canvas.
        assert "Canvas {" not in body, key
        assert "requestPaint()" not in body, key
        assert "ShaderEffect {" in body, key
        assert "fragmentShader:" in body, key


def test_every_visualizer_ships_its_shader_sources_and_compiled_qsb() -> None:
    """Los .qsb son binarios generados; el fuente legible vive al lado.

    Quien modifique una ola, una cinta o un sprite edita el .vert/.frag y
    regenera el .qsb con qsb; la shell sólo consume el binario.
    """
    for key, (vert, frag) in SHADERS.items():
        qml = contents(AMBIENT[key])
        for name in (vert, frag):
            source = MUSIC / name
            binary = MUSIC / (name + ".qsb")
            assert source.is_file(), name
            assert binary.is_file(), binary.name
            assert binary.stat().st_size > 64, binary.name
            assert f'"{name}.qsb"' in qml, (key, name)
        # El bloque de uniforms y los atributos de Qt están en el vertex.
        vert_body = contents(MUSIC / vert)
        assert "#version 440" in vert_body
        assert "qt_Matrix" in vert_body
        assert "qt_Opacity" in vert_body
        frag_body = contents(MUSIC / frag)
        assert "#version 440" in frag_body
        assert "layout(location = 0) out vec4 fragColor;" in frag_body
        assert "fragColor" in frag_body


def test_each_ambient_visualizer_has_a_data_hook_and_no_paint_loop() -> None:
    for key, path in AMBIENT.items():
        body = contents(path)
        assert "onLevelsChanged" in body, key
        assert "requestPaint" not in body, key


def test_frame_loops_keep_motion_smooth_even_if_the_sampler_stalls() -> None:
    """El temporizador propio integra dt; los niveles sólo traen datos."""
    expected = {
        "swell": "interval: 16",
        "aurora": "interval: 16",
        "led": "interval: 33",
        "segments": "interval: 33",
        "embers": "interval: 33",
        "sparkles": "interval: 33",
        "rain": "interval: 16",
        "scope": "interval: 16",
        "lava": "interval: 16",
        "retrowave": "interval: 16",
    }
    for key, interval in expected.items():
        body = contents(AMBIENT[key])
        assert "Timer {" in body, key
        assert interval in body, key
        # El Timer se pausa cuando la ventana no se ve.
        assert "running: root.active && root.visible" in body, key
        if key == "segments":
            # Segmentos sólo mueve el peak hold opcional.
            assert "onTriggered: root.tickPeaks()" in body
        else:
            assert "onTriggered: root.tick()" in body


def test_the_background_visualizer_wires_the_ambient_styles() -> None:
    visualizer = contents(DESKTOP_VISUALIZER)

    for component in (
        "SwellVisualizer",
        "SegmentsVisualizer",
        "LedVisualizer",
        "AuroraVisualizer",
        "EmbersVisualizer",
        "SparklesVisualizer",
    ):
        assert component in visualizer

    for key in ("swell", "segments", "led", "aurora", "embers", "sparkles"):
        assert f'root.visualizerStyle === "{key}"' in visualizer

    # Los estilos ambientales no deben salir a través de Spectrum.
    assert "spectrumStyle" in visualizer


def test_the_design_panel_offers_the_ambient_styles() -> None:
    panel = contents(DESIGN_PANEL)

    for key in ("swell", "segments", "led", "aurora", "embers", "sparkles"):
        assert f'key: "{key}"' in panel
    for icon in ("swell", "segments", "led", "aurora", "embers", "sparkles"):
        assert f'icon: "{icon}"' in panel
    assert 'label: "Segmentos"' in panel
    assert 'note: "Barras sólidas partidas en bloques, como un Núcleo troceado."' in panel


def test_swell_supports_thickness_and_opacity() -> None:
    body = contents(AMBIENT["swell"])

    assert "property real thickness: 0.72" in body
    # Amplitud de cresta: 10% del alto en reposo, hasta el grosor elegido
    # con los graves a tope, con tope en 90 % del alto.
    assert "property real uSpan: 0.10" in body
    assert "(Math.max(0.10, Math.min(0.90, root.thickness)) - 0.10)" in body
    assert "* Math.pow(root.bass, 0.85)" in body
    # La transparencia llega por opacity desde DesktopVisualizer.
    visualizer = contents(DESKTOP_VISUALIZER)
    assert "opacity: root.swellOpacity" in visualizer


def test_swell_follows_palette_changes() -> None:
    body = contents(AMBIENT["swell"])

    # Los colores son uniformes vivos: al cambiar el tema o el color propio
    # la ola se repinta sola con la paleta efectiva.
    assert "VisualizerPalette {" in body
    assert "property color uPrimary: palette.primary" in body
    assert "property color uTertiary: palette.tertiary" in body


def test_swell_is_a_full_strip_shader() -> None:
    """El shader cubre el item entero en cualquier borde y dibuja la ola
    con la receta de siempre: relleno opaco hasta el fondo, halo ancho y
    filete nítido, compuestos en premultiplicado."""
    frag = contents(MUSIC / "swell.frag")

    assert "v_uv" in frag
    for harmonic in ("0.36 * sin(6.0", "0.26 * sin(10.0",
                     "0.14 * sin(16.0", "0.07 * sin(26.0"):
        assert harmonic in frag, harmonic
    assert "tanh_(" in frag
    assert "1.0 - uSpan * (0.5 + 0.5 * tanh_(wave * 1.15));" in frag
    # El relleno baja hasta el borde: smoothstep con el píxel como umbral.
    assert "float fillMask = smoothstep(0.0, 1.0 / uPixelH, d);" in frag
    # Halo tenue y filete nítido, y orden de composición over.
    assert "float srcHalo = 0.28 * haloMask;" in frag
    assert "fragColor = acc * qt_Opacity;" in frag


def test_swell_updates_only_three_floats_per_frame() -> None:
    """La CPU integra fase y envolventes; la GPU pinta el píxel entero."""
    body = contents(AMBIENT["swell"])

    assert "root.phase += dt * (1.0 + root.treble * 2.4);" in body
    assert "root.bass +=" in body
    assert "root.treble +=" in body
    # Sin Canvas: nada de requestPaint ni buffers de cresta.
    assert "Canvas {" not in body
    assert "requestPaint" not in body
    assert "crestYs" not in body


def test_led_supports_thickness_rows_peaks_and_mirror() -> None:
    body = contents(AMBIENT["led"])
    frag = contents(MUSIC / "led.frag")
    texture = contents(MUSIC / "LevelsTexture.qml")

    assert "property real thickness: 0.72" in body
    assert "property real rounding: 0.0" in body
    assert "property int columns: 56" in body
    assert "property int rows: 8" in body
    assert "property bool peaks: true" in body
    assert "property bool mirror: false" in body
    assert "Math.max(8, Math.min(128," in body
    assert "Math.round(root.columns)))" in body
    assert "Math.max(4, Math.min(12," in body
    assert "Math.round(root.rows))" in body
    # El grosor, redondeo, filas, picos y espejo viajan como uniformes.
    assert "property int uColumns: root.columnCount" in body
    assert "property real uThickness: root.thickness" in body
    assert "property real uRounding: root.rounding" in body
    assert "property int uRows: root.rowCount" in body
    assert "property int uPeaks: root.peaks ? 1 : 0" in body
    assert "property int uMirror: root.mirror ? 1 : 0" in body
    assert "clamp(uThickness, 0.1, 1.0)" in frag
    assert "float rows = float(clamp(uRows, 4, 12));" in frag
    assert "float usableH = uH * 0.88;" in frag
    assert "float gap = max(2.0, segH * 0.24);" in frag
    assert "float roundedBox(vec2 p, vec2 halfExt, float r)" in frag
    assert "clamp(uRounding, 0.0, 1.0) * min(halfW, halfH)" in frag
    assert "texture(uData," in frag
    assert "0.25)).r" in frag
    assert "0.75)).r" in frag
    assert "if (uPeaks != 0 && peak > 0.06)" in frag
    assert "if (uMirror != 0)" in frag
    assert "float band = float(ci);" in frag
    # La textura de datos es el componente compartido 128×2.
    assert "LevelsTexture {" in body
    assert "active: root.active" in body
    assert "rows: 2" in body
    assert "property var uData: dataTexture.texture" in body
    assert "ShaderEffectSource {" in texture
    assert "textureSize: Qt.size(128, Math.max(1, root.rows))" in texture


def test_led_smoothing_and_peak_hold_stay_in_cpu_state() -> None:
    body = contents(AMBIENT["led"])

    assert "smooth[i] += (level - smooth[i]) * 0.42;" in body
    assert "peaks[i] = Math.max(smooth[i], peaks[i] - dt * 0.42);" in body
    assert "SpectrumMath.resampleLevels(feed.levels, columns)" in body
    assert "property var uData: dataTexture.texture" in body
    assert "LevelsTexture {" in body
    # Sin estados fantasma al cambiar de columnas o apagar el estilo.
    assert "onColumnCountChanged" in body
    assert "if (!root.active)" in body
    assert "running: root.active && root.visible" in body


def test_aurora_fits_its_ribbons_inside_the_strip_in_the_shader() -> None:
    body = contents(AMBIENT["aurora"])
    frag = contents(MUSIC / "aurora.frag")

    assert "property real thickness: 1.0" in body
    assert "property int ribbons: 3" in body
    assert "property real speed: 1.0" in body
    assert "property real treble: 0" in body
    assert "property real uPhase: root.phase" in body
    assert "property real uEnergy: root.energy" in body
    assert "property real uTreble: root.treble" in body
    assert "property int uRibbons: root.ribbons" in body
    assert "property real uThickness: root.thickness" in body
    assert "root.phase += dt * root.speed * (0.45 + treble * 1.7);" in body
    # Las cintas se calculan en el shader con encaje por píxel.
    assert "vec4 ribbon(vec3 color, float baseY, float ampF, float thick," in frag
    assert "float rawAmp = (0.22 + 0.44 * e) * ampF * th * (1.0 + extraAmp);" in frag
    assert "float rawHalf = thick * (0.45 + 0.75 * e) * th" in frag
    assert "float fit = reach > 0.0" in frag
    assert "min(1.0, min((centerY - pad) / reach," in frag
    assert "(1.0 - pad - centerY) / reach))" in frag
    assert "float sc = max(0.12, fit);" in frag
    # Nº de cintas configurable (1..6) y una de ellas movida por agudos.
    assert "int count = clamp(uRibbons, 1, 6);" in frag
    assert "for (int i = 0; i < 6; ++i)" in frag
    assert "if (i >= count)" in frag
    assert "float extra = (kind == 1 || count == 1) ? treble * 0.85" in frag
    assert "acc += ribbon(col, baseY, ampF, thick, offset, extra);" in frag
    # Colores desde la paleta efectiva (tema o color propio).
    assert "VisualizerPalette {" in body
    assert "property color uPrimary: palette.primary" in body
    assert "property color uTertiary: palette.tertiary" in body
    assert "property color uSecondary: palette.secondary" in body


def test_sparkles_react_to_the_music() -> None:
    body = contents(AMBIENT["sparkles"])

    assert "property real energy: 0" in body
    assert "property real bass: 0" in body
    assert "property real beat: 0" in body
    assert "root.beatCooldown" in body
    assert "const jump = Math.max(bassTarget - previousBass," in body
    assert "root.beat = 1;" in body
    assert "s.glow +=" in body
    assert "const target = Math.min(1, raw * 3.4);" in body
    # El golpe empuja hacia una velocidad objetivo que se sigue con
    # suavizado: acelera y frena sin sacudidas.
    assert "const riseTarget = 0.012 + 0.11 * root.energy" in body
    assert "+ 0.20 * root.beat;" in body
    assert "root.glide +=" in body
    assert "const rise = root.glide * s.speed * dt;" in body
    assert "const master = 0.05 + 0.95 * Math.max(" in body
    assert "root.beat * 0.85);" in body
    assert "+ 0.75 * root.beat);" in body
    assert "s.glow" in body.split("function tick()", 1)[1]


def test_sparkles_wobble_integrates_its_phase() -> None:
    """Cambiar la frecuencia del vaivén no teletransporta estrellas.

    El vaivén era sin(t·f + fase) con f dependiente de la energía: al
    cambiar f, el argumento saltaba t·Δf y tras minutos de sesión las
    estrellas brincaban de golpe (la "embolia"). La fase se integra por
    fotograma con una velocidad que también se suaviza.
    """
    body = contents(AMBIENT["sparkles"])

    assert "s.wob += dt * root.wobSpeed;" in body
    assert "Math.sin(s.wob + s.drift)" in body
    assert "root.wobSpeed +=" in body
    assert "(0.7 + 1.8 * root.energy) - root.wobSpeed" in body
    # El bug original ya no puede volver: el tiempo total no se multiplica
    # por una frecuencia variable dentro del seno del vaivén.
    assert "Math.sin(t * (0.7 + 1.8 * root.energy)" not in body


def test_sparkles_cache_their_palette_and_draw_as_sprites() -> None:
    """La simulación cachea 64 colores; la GPU pinta cada estrella."""
    body = contents(AMBIENT["sparkles"])
    frag = contents(MUSIC / "sparkle.frag")

    assert "readonly property string paletteKey:" in body
    assert "onPaletteKeyChanged: root.buildPalette()" in body
    assert "function buildPalette()" in body
    assert "root.colorLut = lut;" in body
    assert "model: root.active ? 96 : 0" in body
    assert "delegate: ShaderEffect {" in body
    assert 'vertexShader: "sparkle.vert.qsb"' in body
    assert 'fragmentShader: "sparkle.frag.qsb"' in body
    # El sprite dibuja halo + cruz de 4 puntas + núcleo en un solo quad.
    assert "uR * 3.1" in frag
    assert "uR * 0.4" in frag
    assert "ax - uLen, ay - w * 0.5" in frag
    assert "ay - uLen, ax - w * 0.5" in frag
    assert "uR * 0.75" in frag
    assert "fragColor = acc * qt_Opacity;" in frag


def test_sparkles_fade_before_the_height_limit() -> None:
    body = contents(AMBIENT["sparkles"])

    assert "const fadePx = Math.max(14, h * 0.18);" in body
    assert "const edgeDist = Math.min(s.y * h, (1.04 - s.y) * h);" in body
    assert "const edge = Math.max(0, Math.min(1, edgeDist / fadePx));" in body
    assert "const fade = edge * edge * (3 - 2 * edge);" in body
    assert "const a = Math.min(1, tw * master * (0.10 + 0.90 * live)" in body


def test_embers_keep_their_simulation_and_render_as_sprites() -> None:
    body = contents(AMBIENT["embers"])
    frag = contents(MUSIC / "ember.frag")

    # Física y emisión de siempre.
    assert "dt * (7 + 60 * Math.pow(e, 1.25))" in body
    assert "while (spawnAcc >= 1 && embers.length < 90)" in body
    assert "vy: -(26 + Math.random() * 40 + 68 * e)" in body
    assert "p.x += (p.vx + Math.sin(p.age * 2.3 + p.seed) * 10) * dt;" in body
    assert "const flicker = 0.72" in body
    assert "Math.sin(p.age * 13 + p.seed * 7)" in body
    assert "maxAge: 2.4 + Math.random() * 2.6" in body
    # Paleta cacheada (cuerpo y corazón) y sprites en vez de Canvas.
    assert "readonly property string paletteKey:" in body
    assert "onPaletteKeyChanged: root.buildPalette()" in body
    assert "function buildPalette()" in body
    assert "bodyLut.push(Qt.rgba(body.r, body.g, body.b, 1));" in body
    assert "model: root.active ? 90 : 0" in body
    assert "delegate: ShaderEffect {" in body
    assert 'vertexShader: "ember.vert.qsb"' in body
    assert 'fragmentShader: "ember.frag.qsb"' in body
    # Halo (3.4), cuerpo (1.0) y corazón (0.5), con sus alfas originales.
    assert "uR * 3.4" in frag
    assert "a * 0.16" in frag
    assert "a * 0.85" in frag
    assert "uR * 0.5" in frag
    assert "a * 0.9" in frag
    assert "fragColor = acc * qt_Opacity;" in frag


def test_led_and_swell_use_configurable_column_count_and_peak_margin() -> None:
    led = contents(AMBIENT["led"])
    visualizer = contents(DESKTOP_VISUALIZER)

    assert "property int columns: 56" in led
    assert "Math.max(8, Math.min(128," in led
    assert "Math.round(root.columns)))" in led
    assert "columns: root.ledCount" in visualizer


def test_segments_is_nucleo_split_into_blocks_with_optional_peaks() -> None:
    body = contents(AMBIENT["segments"])
    frag = contents(MUSIC / "segments.frag")
    visualizer = contents(DESKTOP_VISUALIZER)
    icon = contents(REPOSITORY_ROOT / "modules" / "secondmenu" / "ConfigIcon.qml")

    # Base de Núcleo: mismas propiedades por defecto que las barras sólidas.
    assert "property real thickness: 0.70" in body
    assert "property real rounding: 1.0" in body
    assert "property int columns: 64" in body
    assert "property int rows: 8" in body
    assert "property bool peaks: false" in body
    assert "property bool mirror: false" in body
    # Mismo suavizado que Núcleo: LevelsSource recibe tantas bandas como
    # columnas y no hay un segundo suavizado encima.
    assert "bars: root.columnCount" in body
    assert "smoothLevels" not in body
    # La textura compartida pasa a 128×2 sólo cuando los picos están activos.
    assert "LevelsTexture {" in body
    assert "levels: root.texLevels" in body
    assert "peaks: root.texPeaks" in body
    assert "rows: root.peaks ? 2 : 1" in body
    assert "property var uData: dataTexture.texture" in body
    assert "ShaderEffectSource {" in contents(MUSIC / "LevelsTexture.qml")
    # El shader reproduce sideHeight y el troceado en filas configurables.
    assert "pow(level, 0.70) * 1.12" in frag
    assert "float maxH = uH * 0.86;" in frag
    assert "float rows = float(clamp(uRows, 4, 12));" in frag
    assert "float gap = max(1.5, maxH / rows * 0.14);" in frag
    assert "float segH = (maxH - gap * (rows - 1.0)) / rows;" in frag
    assert "float barTop = uH - barH;" in frag
    assert "float yTop = max(rowTop, barTop);" in frag
    assert "float stride = segH + gap;" in frag
    assert "float roundedBox(vec2 p, vec2 halfExt, float r)" in frag
    assert "float(ci) / (columns - 1.0)" in frag
    assert "texture(uData," in frag
    assert "uPeaks != 0 ? 0.25 : 0.5" in frag
    # Picos opcionales y modo espejo.
    assert "if (uPeaks != 0 && peak > 0.03)" in frag
    assert "if (uMirror != 0)" in frag
    # Cableado y aspecto.
    assert "SegmentsVisualizer {" in visualizer
    assert "columns: root.segmentsCount" in visualizer
    assert "rows: root.segmentsRows" in visualizer
    assert "peaks: root.segmentsPeaks" in visualizer
    assert "mirror: root.segmentsMirror" in visualizer
    assert "thickness: root.segmentsThickness" in visualizer
    assert "rounding: root.segmentsRounding" in visualizer
    assert "opacity: root.segmentsOpacity" in visualizer
    assert 'root.kind === "segments"' in icon

def test_every_visualizer_exposes_the_common_improvements() -> None:
    """Ganancia, ataque/caída, color propio y pausa por visibilidad."""
    for key, path in AMBIENT.items():
        body = contents(path)
        assert "property real gain: 1.0" in body, key
        assert "property real attack: 0.45" in body, key
        assert "property real release: 0.35" in body, key
        assert "property bool useCustomColor: false" in body, key
        assert 'property color customColor: "#ff7a5c"' in body, key
        assert "VisualizerPalette {" in body, key
        assert "useCustom: root.useCustomColor" in body, key
        assert "customColor: root.customColor" in body, key
        assert "gain: root.gain" in body, key
        assert "attack: root.attack" in body, key
        assert "release: root.release" in body, key
        assert "running: root.active && root.visible" in body, key

    source = contents(LEVELS_SOURCE)
    assert "property real gain: 1.0" in source
    assert "property real attack: SpectrumMath.ATTACK" in source
    assert "property real release: SpectrumMath.RELEASE" in source
    assert "root.attack, root.release" in source
    assert "next[i] * gain" in source
    assert "running: root.active && root.visible" in source

    palette = contents(MUSIC / "VisualizerPalette.qml")
    assert "property bool useCustom: false" in palette
    assert "property color customColor:" in palette
    assert "Theme.m3Primary" in palette
    assert "Theme.m3Tertiary" in palette
    assert "Theme.m3Secondary" in palette


def test_levels_texture_is_the_shared_data_texture() -> None:
    """LED y Segmentos comparten el mismo componente de textura 128×2."""
    texture = contents(MUSIC / "LevelsTexture.qml")
    led = contents(AMBIENT["led"])
    segments = contents(AMBIENT["segments"])

    assert "property bool active: false" in texture
    assert "property var levels: []" in texture
    assert "property var peaks: []" in texture
    assert "property int rows: 1" in texture
    assert "model: root.active ? 128 : 0" in texture
    assert "row 0" not in texture  # sin docs obsoletas de una sola fila
    assert "ShaderEffectSource {" in texture
    assert "textureSize: Qt.size(128, Math.max(1, root.rows))" in texture
    for body in (led, segments):
        assert "LevelsTexture {" in body
        assert "property var uData: dataTexture.texture" in body


def test_retrowave_has_no_opaque_background_and_scope_trace_is_continuous() -> None:
    retro = contents(MUSIC / "retrowave.frag")
    scope = contents(MUSIC / "scope.frag")

    # Retrowave parte de transparente y compone alfa premultiplicado: no
    # pinta cielo/suelo opacos que tapen el wallpaper.
    assert "vec4 acc = vec4(0.0);" in retro
    assert "fragColor = acc * qt_Opacity;" in retro
    assert "fragColor = vec4(col, 1.0)" not in retro
    assert "skyTop" not in retro

    # El osciloscopio no desplaza la onda con fract(): sin salto interior.
    assert "float t = clamp(v_uv.x, 0.0, 1.0);" in scope
    assert "fract(v_uv.x + uPhase)" not in scope


def test_new_styles_are_shader_visualizers_with_own_controls() -> None:
    expected = {
        "rain": ("RainVisualizer.qml", "rain.frag", ("density", "speed", "uDensity")),
        "scope": ("ScopeVisualizer.qml", "scope.frag", ("thickness", "uThickness")),
        "lava": ("LavaVisualizer.qml", "lava.frag", ("scale", "speed", "uScale")),
        "retrowave": (
            "RetrowaveVisualizer.qml", "retrowave.frag", ("speed", "uBass")
        ),
    }
    for key, (qml_name, frag_name, tokens) in expected.items():
        body = contents(MUSIC / qml_name)
        frag = contents(MUSIC / frag_name)
        assert "LevelsSource {" in body, key
        assert "VisualizerPalette {" in body, key
        assert "ShaderEffect {" in body, key
        assert f'"{key}.vert.qsb"' in body, key
        assert f'"{key}.frag.qsb"' in body, key
        assert "Timer {" in body, key
        assert "running: root.active && root.visible" in body, key
        assert "onLevelsChanged" in body, key
        assert "property real uPhase: root.phase" in body, key
        assert "property real uEnergy: root.energy" in body, key
        for prop in ("uPrimary", "uTertiary", "uSecondary"):
            assert f"palette.{prop[1:].lower()}" in body, (key, prop)
        for token in tokens:
            assert token in body or token in frag, (key, token)
        assert "fragColor = acc * qt_Opacity;" in frag or "qt_Opacity" in frag, key
        assert "Canvas {" not in body, key
        assert "requestPaint" not in body, key


def test_led_and_segments_share_rows_peaks_and_mirror_settings() -> None:
    visualizer = contents(DESKTOP_VISUALIZER)
    settings = contents(MUSIC / "MusicSettings.qml")
    shell = contents(REPOSITORY_ROOT / "shell.qml")
    panel = contents(REPOSITORY_ROOT / "modules" / "secondmenu" / "DesignPanel.qml")

    for prop in ("ledRows", "ledPeaks", "ledMirror",
                 "segmentsRows", "segmentsPeaks", "segmentsMirror"):
        assert f"property " in visualizer
        assert f": root.{prop}" in visualizer
        assert f"desktopVisualizer{prop[0].upper() + prop[1:]}" in settings
        assert f"desktopVisualizer2{prop[0].upper() + prop[1:]}" in settings
        assert f"{prop}: musicSettingsStore.desktopVisualizer" in shell
        assert f"{prop}: musicSettingsStore.desktopVisualizer2" in shell

    assert '"ledRows"' in settings
    assert '"segmentsRows"' in settings
    assert '"ledPeaks"' in settings
    assert '"ledMirror"' in settings
    assert '"segmentsPeaks"' in settings
    assert '"segmentsMirror"' in settings
    for key in ("ledRows", "ledPeaks", "ledMirror",
                "segmentsRows", "segmentsPeaks", "segmentsMirror"):
        assert f'"{key}"' in panel, key


GLASS = {
    "glassSwell": MUSIC / "GlassSwellVisualizer.qml",
    "glassSolid": MUSIC / "GlassSolidVisualizer.qml",
    "glassSegments": MUSIC / "GlassSegmentsVisualizer.qml",
}

GLASS_SHADERS = {
    "glassSwell": ("glassswell.vert", "glassswell.frag"),
    "glassSolid": ("glasssolid.vert", "glasssolid.frag"),
    "glassSegments": ("glasssegments.vert", "glasssegments.frag"),
}


def test_glass_visualizers_are_gpu_only_and_share_the_levels_source() -> None:
    """Las tres variantes de cristal pasan por LevelsSource y pintan en GPU."""
    for key, path in GLASS.items():
        body = contents(path)
        assert "LevelsSource {" in body, key
        assert "waves.json" not in body, key
        assert "SpectrumFeed" not in body, key
        assert "property bool active: false" in body, key
        assert "property bool playing: false" in body, key
        assert "Canvas {" not in body, key
        assert "onLevelsChanged" in body if key != "glassSolid" else True
        assert "requestPaint" not in body, key
        assert "ShaderEffect {" in body, key
        assert "fragmentShader:" in body, key
        # La paleta efectiva aporta el tono base del entorno (la luz perla
        # del vidrio sale de la paleta).
        assert "VisualizerPalette {" in body, key
        assert "useCustom: root.useCustomColor" in body, key
        assert "customColor: root.customColor" in body, key
        assert "property color uSurface: palette.surface" in body, key
        assert "property color uPrimary: palette.primary" in body, key
        assert "property color uTertiary: palette.tertiary" in body, key

    palette = contents(MUSIC / "VisualizerPalette.qml")
    assert "property color surface: Theme.m3SurfaceContainer" in palette


def test_glass_visualizers_ship_compiled_shaders_with_glass_cues() -> None:
    for key, (vert, frag) in GLASS_SHADERS.items():
        qml = contents(GLASS[key])
        for name in (vert, frag):
            source = MUSIC / name
            binary = MUSIC / (name + ".qsb")
            assert source.is_file(), name
            assert binary.is_file(), binary.name
            assert binary.stat().st_size > 64, binary.name
            assert f'"{name}.qsb"' in qml, (key, name)

        vert_body = contents(MUSIC / vert)
        assert "#version 440" in vert_body
        assert "qt_Matrix" in vert_body
        assert "qt_Opacity" in vert_body
        assert "uSurface" in vert_body
        assert "uPrimary" in vert_body

        frag_body = contents(MUSIC / frag)
        assert "#version 440" in frag_body
        assert "layout(location = 0) out vec4 fragColor;" in frag_body
        # Mismo lenguaje de cristal: bisel 3D, especular, filo perla,
        # cáustica/dispersión, grano estático y paleta + surface.
        assert "uPrimary" in frag_body
        assert "uSecondary" in frag_body
        assert "uTertiary" in frag_body
        assert "uSurface" in frag_body
        assert "vec4 over(vec4 s, vec4 d)" in frag_body
        assert "hash21" in frag_body
        assert "bevel" in frag_body
        assert "spec" in frag_body
        assert "rim" in frag_body
        assert "pearl" in frag_body
        assert "qt_Opacity" in frag_body


def test_glass_solid_is_the_static_nucleo_geometry_in_glass() -> None:
    body = contents(GLASS["glassSolid"])
    frag = contents(MUSIC / "glasssolid.frag")
    visualizer = contents(DESKTOP_VISUALIZER)

    assert "property real thickness: 0.70" in body
    assert "property real rounding: 1.0" in body
    assert "property int columns: 128" in body
    assert "Math.max(8," in body
    assert "Math.min(128, Math.round(root.columns)))" in body
    assert "rows: 1" in body
    assert "LevelsTexture {" in body
    # Estático: sin Timer ni fase; sólo la textura de niveles por columna.
    assert "Timer {" not in body
    assert "property real uPhase" not in body
    assert "uPhase" not in frag
    assert "property int uColumns: root.columnCount" in body
    assert "property real uThickness: root.thickness" in body
    assert "property real uRounding: root.rounding" in body
    assert "property var uData: dataTexture.texture" in body
    # Misma geometría de Núcleo que spectrum.frag, por pieza de vidrio.
    assert "float pitch = uW / columns;" in frag
    assert "float sh = clamp(pow(level, 0.70) * 1.12, 0.0, 1.0);" in frag
    assert "float visibleH = max(segW * 0.5, sh * uH * 0.86);" in frag
    assert "float radius = segW * 0.5 * clamp(uRounding, 0.0, 1.0);" in frag
    assert "texture(uData," in frag
    assert "vec4 over(vec4 s, vec4 d)" in frag

    assert "GlassSolidVisualizer {" in visualizer
    assert 'root.visualizerStyle === "glassSolid"' in visualizer
    assert "columns: root.glassSolidCount" in visualizer
    assert "thickness: root.glassSolidThickness" in visualizer
    assert "rounding: root.glassSolidRounding" in visualizer
    assert "opacity: root.glassSolidOpacity" in visualizer


def test_glass_swell_keeps_the_harmonics_and_animates_phase() -> None:
    body = contents(GLASS["glassSwell"])
    frag = contents(MUSIC / "glassswell.frag")
    visualizer = contents(DESKTOP_VISUALIZER)

    assert "property real thickness: 0.72" in body
    assert "property real uSpan: 0.10" in body
    assert "(Math.max(0.10, Math.min(0.90, root.thickness)) - 0.10)" in body
    assert "Math.pow(root.bass, 0.85)" in body
    assert "Timer {" in body
    assert "interval: 16" in body
    assert "running: root.active && root.visible" in body
    assert "onTriggered: root.tick()" in body
    assert "function onLevelsChanged()" in body
    assert "root.phase += dt * (1.0 + root.treble * 2.4);" in body
    assert "property real uPixelH: Math.max(1, height)" in body
    assert "property real uPhase: root.phase" in body
    assert "property real uSpan: 0.10" in body
    # Los cuatro armónicos, el plegado tanh y la cresta a lo Oleaje.
    assert "0.36 * sin(a1)" in frag
    assert "0.26 * sin(a2)" in frag
    assert "0.14 * sin(a3)" in frag
    assert "0.07 * sin(a4)" in frag
    assert "tanh_(" in frag
    assert "float crest = 1.0 - uSpan * (0.5 + 0.5 * th);" in frag
    assert "fragColor = col * cov * qt_Opacity;" in frag

    assert "GlassSwellVisualizer {" in visualizer
    assert 'root.visualizerStyle === "glassSwell"' in visualizer
    assert "thickness: root.glassSwellThickness" in visualizer
    assert "opacity: root.glassSwellOpacity" in visualizer


def test_glass_segments_keeps_blocks_peaks_and_mirror() -> None:
    body = contents(GLASS["glassSegments"])
    frag = contents(MUSIC / "glasssegments.frag")
    visualizer = contents(DESKTOP_VISUALIZER)
    panel = contents(DESIGN_PANEL)

    assert "property real thickness: 0.70" in body
    assert "property real rounding: 1.0" in body
    assert "property int columns: 64" in body
    assert "property int rows: 8" in body
    assert "property bool peaks: false" in body
    assert "property bool mirror: false" in body
    assert "Math.max(8," in body
    assert "Math.min(128, Math.round(root.columns)))" in body
    assert "Math.max(4, Math.min(12," in body
    assert "Math.round(root.rows))" in body
    assert "Timer {" in body
    assert "interval: 33" in body
    assert "running: root.active && root.visible && root.peaks" in body
    assert "onTriggered: root.tickPeaks()" in body
    assert "function onLevelsChanged()" in body
    assert "rows: root.peaks ? 2 : 1" in body
    assert "peaks: root.texPeaks" in body
    assert "property var uData: dataTexture.texture" in body
    assert "property int uRows: root.rowCount" in body
    assert "property int uPeaks: root.peaks ? 1 : 0" in body
    assert "property int uMirror: root.mirror ? 1 : 0" in body
    # Mismo troceado en filas que Segmentos, con picos y espejo.
    assert "float rows = float(clamp(uRows, 4, 12));" in frag
    assert "float maxH = uH * 0.86;" in frag
    assert "float gap = max(1.5, maxH / rows * 0.14);" in frag
    assert "float segH = (maxH - gap * (rows - 1.0)) / rows;" in frag
    assert "float stride = segH + gap;" in frag
    assert "texture(uData," in frag
    assert "float band = float(ci);" in frag
    assert "if (uMirror != 0)" in frag
    assert "if (uPeaks != 0 && peak > 0.03)" in frag

    assert "GlassSegmentsVisualizer {" in visualizer
    assert 'root.visualizerStyle === "glassSegments"' in visualizer
    assert "columns: root.glassSegmentsCount" in visualizer
    assert "rows: root.glassSegmentsRows" in visualizer
    assert "peaks: root.glassSegmentsPeaks" in visualizer
    assert "mirror: root.glassSegmentsMirror" in visualizer
    assert "thickness: root.glassSegmentsThickness" in visualizer
    assert "rounding: root.glassSegmentsRounding" in visualizer
    assert "opacity: root.glassSegmentsOpacity" in visualizer
    for knob in ("glassSegmentsCount", "glassSegmentsRows",
                 "glassSegmentsThickness", "glassSegmentsRounding",
                 "glassSegmentsOpacity", "glassSegmentsPeaks",
                 "glassSegmentsMirror"):
        assert f'"{knob}"' in panel, knob


def test_the_design_panel_offers_the_glass_styles() -> None:
    panel = contents(DESIGN_PANEL)
    icon = contents(REPOSITORY_ROOT / "modules" / "secondmenu" / "ConfigIcon.qml")

    for key, label in (
        ("glassSolid", "Núcleo Cristal"),
        ("glassSwell", "Oleaje Cristal"),
        ("glassSegments", "Segmentos Cristal"),
    ):
        assert f'key: "{key}"' in panel, key
        assert f'icon: "{key}"' in panel, key
        assert f'label: "{label}"' in panel, label
        assert f'root.kind === "{key}"' in icon, key
    for knob in ("glassSwellThickness", "glassSwellOpacity",
                 "glassSolidCount", "glassSolidThickness",
                 "glassSolidRounding", "glassSolidOpacity",
                 "glassSegmentsCount", "glassSegmentsThickness",
                 "glassSegmentsRounding", "glassSegmentsOpacity"):
        assert f'"{knob}"' in panel, knob

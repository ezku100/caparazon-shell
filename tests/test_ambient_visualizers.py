"""Contrato de los visualizadores de fondo ambientales.

Oleaje, LED, Aurora, Brasas y Destellos son los estilos "ambientales" del fondo:
cada uno es un componente autocontenido que lee el espectro a través de
LevelsSource (que a su vez usa el sampler compartido SpectrumFeed) y se
dibuja en un Canvas propio. No leen waves.json por su cuenta ni tocan
Spectrum.qml.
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


def test_each_ambient_visualizer_exists_and_uses_the_shared_source() -> None:
    for key, path in AMBIENT.items():
        body = contents(path)
        assert "LevelsSource {" in body, key
        # No leen el sampler por su cuenta: pasan por LevelsSource.
        assert "waves.json" not in body, key
        assert "SpectrumFeed" not in body, key
        assert "Canvas {" in body, key
        assert "property bool active: false" in body, key
        assert "property bool playing: false" in body, key


def test_each_ambient_visualizer_paints_only_when_it_has_data() -> None:
    for key, path in AMBIENT.items():
        body = contents(path)
        # Repintan al llegar niveles nuevos, no en un bucle propio.
        assert "onLevelsChanged" in body, key
        assert "requestPaint()" in body, key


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


def test_led_supports_thickness_and_rounding() -> None:
    body = contents(AMBIENT["led"])

    assert "property real thickness: 0.72" in body
    assert "property real rounding: 0.0" in body
    assert "colW * Math.max(0.1, Math.min(1, root.thickness))" in body
    assert "const round = Math.max(0, Math.min(1, root.rounding))" in body
    assert "function fillSegment(ctx, x, y, w, h, radius)" in body
    assert "quadraticCurveTo(" in body
    assert "round * Math.min(segW, segHReal) * 0.5" in body


def test_swell_supports_thickness_and_opacity() -> None:
    body = contents(AMBIENT["swell"])

    assert "property real thickness: 0.72" in body
    assert "const maxSpan = Math.max(0.10," in body
    assert "Math.min(0.90, root.thickness));" in body
    assert "(maxSpan - 0.10) * Math.pow(e, 0.85)" in body
    # La transparencia llega por opacity desde DesktopVisualizer.
    visualizer = contents(DESKTOP_VISUALIZER)
    assert "opacity: root.swellOpacity" in visualizer


def test_swell_follows_palette_changes() -> None:
    body = contents(AMBIENT["swell"])

    # El degradado se cachea por tamaño, pero también por paleta: al cambiar
    # de estilo de color (Material, OLED, Perla, Ghost, Mamba Negra) Oleaje
    # invalida el cache y se repinta con los colores nuevos.
    assert "readonly property string paletteKey:" in body
    assert '"" + Theme.m3Primary + "|" + Theme.m3Tertiary' in body
    assert "onPaletteKeyChanged:" in body
    assert "canvas.fillGradient = null;" in body
    assert "canvas.edgeGradient = null;" in body
    assert "canvas.requestPaint();" in body
    assert "canvas.gradientPalette === canvas.paletteKey" in body
    assert "canvas.gradientPalette = canvas.paletteKey;" in body
    assert "canvas.rgba(Theme.m3Primary, 1)" in body
    assert "canvas.rgba(Theme.m3Tertiary, 1)" in body


def test_sparkles_react_to_the_music() -> None:
    body = contents(AMBIENT["sparkles"])

    assert "property real energy: 0" in body
    assert "property real bass: 0" in body
    assert "property real beat: 0" in body
    assert "canvas.beatCooldown" in body
    assert "const jump = Math.max(bassTarget - previousBass," in body
    assert "canvas.beat = 1;" in body
    assert "s.glow +=" in body
    assert "const target = Math.min(1, raw * 3.4)" in body
    assert "const rise = (0.012 + 0.11 * canvas.energy" in body
    assert "+ 0.20 * canvas.beat) * s.speed * dt;" in body
    assert "const master = 0.05 + 0.95 * Math.max(" in body
    assert "canvas.energy, canvas.beat * 0.85);" in body
    assert "+ 0.75 * canvas.beat);" in body
    assert "s.glow" in body.split("onPaint:", 1)[1]


def test_sparkles_fade_before_the_height_limit() -> None:
    body = contents(AMBIENT["sparkles"])

    assert "const fadePx = Math.max(14, h * 0.18);" in body
    assert "const edgeDist = Math.min(s.y * h, (1.04 - s.y) * h);" in body
    assert "const edge = Math.max(0, Math.min(1, edgeDist / fadePx));" in body
    assert "const fade = edge * edge * (3 - 2 * edge);" in body
    assert "* fade;" in body



def test_aurora_fits_its_ribbons_inside_the_strip() -> None:
    body = contents(AMBIENT["aurora"])

    assert "const rawAmp = h * (0.22 + 0.44 * e) * ribbon.amp;" in body
    assert "const rawHalf = h * ribbon.thick * (0.45 + 0.75 * e);" in body
    assert "const fit = reach > 0" in body
    assert "Math.min(1, (centerY - pad) / reach," in body
    assert "(h - pad - centerY) / reach)" in body
    assert "const scale = Math.max(0.12, fit);" in body
    assert "const amp = rawAmp * scale;" in body
    assert "const half = rawHalf * scale;" in body


def test_led_and_swell_use_configurable_column_count_and_peak_margin() -> None:
    led = contents(AMBIENT["led"])
    visualizer = contents(DESKTOP_VISUALIZER)

    assert "property int columns: 56" in led
    assert "Math.max(8, Math.min(128, Math.round(root.columns)))" in led
    assert "columns: root.ledCount" in visualizer


def test_segments_is_nucleo_split_into_blocks_without_led_extras() -> None:
    body = contents(AMBIENT["segments"])
    visualizer = contents(DESKTOP_VISUALIZER)
    icon = contents(REPOSITORY_ROOT / "modules" / "secondmenu" / "ConfigIcon.qml")

    # Base de Núcleo: mismas propiedades por defecto que las barras sólidas.
    assert "property real thickness: 0.70" in body
    assert "property real rounding: 1.0" in body
    assert "property int columns: 64" in body
    assert "SpectrumMath.sideHeight(level)" in body
    assert "SpectrumMath.mixColor(" in body
    assert "const rows = 8;" in body
    assert "const maxH = h * 0.86;" in body
    assert "quadraticCurveTo(" in body
    assert "function fillSegment(ctx, x, y, w, h, radius)" in body
    # Mismo suavizado que Núcleo: LevelsSource recibe tantas bandas como
    # columnas y no hay un segundo suavizado encima.
    assert "bars: root.columnCount" in body
    assert "smoothLevels" not in body
    # Como Núcleo: una barra continua que sube y baja; los huecos sólo la
    # cortan y el segmento superior se recorta a la altura real.
    assert "const barH = Math.max(segW * 0.5," in body
    assert "SpectrumMath.sideHeight(level) * maxH);" in body
    assert "const barTop = h - barH;" in body
    assert "const y = Math.max(rowTop, barTop);" in body
    assert "const rowBottom = h - s * (segH + gap);" in body
    assert "const gap = Math.max(1.5, maxH / rows * 0.14);" in body
    assert "const segH = (maxH - gap * (rows - 1)) / rows;" in body
    # Sin los efectos extra de LED: ni peak hold, ni celdas fantasma, ni
    # cuantización por filas, ni glow.
    code = body.split("*/", 1)[1]
    assert "property var peaks" not in code
    assert "peaks[" not in code
    assert "rows <= 1 ? 0 : s / (rows - 1)" not in code
    assert "glow" not in code.lower()
    # Cableado y aspecto.
    assert "SegmentsVisualizer {" in visualizer
    assert "columns: root.segmentsCount" in visualizer
    assert "thickness: root.segmentsThickness" in visualizer
    assert "rounding: root.segmentsRounding" in visualizer
    assert "opacity: root.segmentsOpacity" in visualizer
    assert 'root.kind === "segments"' in icon

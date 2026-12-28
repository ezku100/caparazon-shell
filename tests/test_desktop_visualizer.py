"""Contrato del visualizador de audio de fondo.

El visualizador de fondo vive en una capa layer-shell por encima del
wallpaper y por debajo de ventanas, barra y dock. Se crea en el monitor
principal y, si está activado, también en los secundarios. Puede ir abajo
(por defecto), arriba o a un lado, con un grosor elegible en Diseño, y la
forma se elige en el mismo selector (quitar, escamas, mareas, núcleo, oleaje,
LED, aurora, brasas o destellos). Comparte el sampler con los demás espectros
de la shell.
"""

from __future__ import annotations

import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
VISUALIZER = REPOSITORY_ROOT / "modules" / "music" / "DesktopVisualizer.qml"
SETTINGS = REPOSITORY_ROOT / "modules" / "music" / "MusicSettings.qml"
SPECTRUM = REPOSITORY_ROOT / "modules" / "music" / "Spectrum.qml"
SPECTRUM_MATH = REPOSITORY_ROOT / "modules" / "music" / "SpectrumMath.js"
FEED = REPOSITORY_ROOT / "theme" / "SpectrumFeed.qml"
THEME_QMLDIR = REPOSITORY_ROOT / "theme" / "qmldir"
SHELL = REPOSITORY_ROOT / "shell.qml"
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"
DESIGN_PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "DesignPanel.qml"


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_the_background_visualizer_exists() -> None:
    assert VISUALIZER.is_file()


def test_the_visualizer_has_configurable_anchors_and_size() -> None:
    visualizer = contents(VISUALIZER)
    shell = contents(SHELL)

    assert "PanelWindow {" in visualizer
    assert "left: root.visualizerPosition !== \"right\"" in visualizer
    assert "right: root.visualizerPosition !== \"left\"" in visualizer
    assert "top: root.visualizerPosition !== \"bottom\"" in visualizer
    assert "bottom: root.visualizerPosition !== \"top\"" in visualizer
    assert "top: true" not in visualizer
    assert "readonly property real sizeFraction:" in visualizer
    assert 'visualizerPosition === "left"' in visualizer
    assert 'visualizerPosition === "right"' in visualizer
    assert "implicitWidth: root.vertical ? root.thickness : 0" in visualizer
    assert "implicitHeight: root.vertical ? 0 : root.thickness" in visualizer
    assert "exclusiveZone: -2" in visualizer
    assert "exclusionMode: ExclusionMode.Ignore" not in visualizer
    assert "focusable: false" in visualizer
    assert "WlrLayershell.keyboardFocus: WlrKeyboardFocus.None" in visualizer
    assert "mask: Region {" in visualizer
    assert "width: 0" in visualizer
    assert "height: 0" in visualizer

    assert 'import "modules/music"' in shell
    assert "MusicSettings {" in shell
    assert "DesktopVisualizer {" in shell
    assert "musicSettingsStore.loaded" in shell
    assert "musicSettingsStore.desktopVisualizer" in shell
    # Por defecto se crea una ventana por monitor; la opción de Diseño puede
    # limitarla al principal.
    assert "model: shellRoot.desktopVisualizerScreens" in shell
    assert "musicSettingsStore.desktopVisualizerSecondary" in shell


def test_the_visualizer_is_created_on_every_monitor() -> None:
    shell = contents(SHELL)
    visualizer = contents(VISUALIZER)

    assert "delegate: DesktopVisualizer {" in shell
    assert "readonly property var desktopVisualizerScreens" in shell
    assert "return Quickshell.screens;" in shell
    assert "return primary !== null ? [primary] : [];" in shell
    # Como Bar y Dock: Variants inyecta modelData y el PanelWindow se ancla
    # a esa pantalla.
    assert "required property var modelData" in visualizer
    assert "screen: modelData" in visualizer
    assert "screen: ShellLayout.primaryScreen" not in shell


def test_the_visualizer_lives_above_wallpaper_and_behind_panels() -> None:
    visualizer = contents(VISUALIZER)

    # Bottom queda sobre Background (wallpaper) y debajo de Top/Overlay.
    assert "WlrLayershell.layer: WlrLayer.Bottom" in visualizer
    assert "WlrLayer.Background" not in visualizer


def test_the_visualizer_draws_bars_and_waves_from_the_bottom() -> None:
    visualizer = contents(VISUALIZER)

    assert "Spectrum {" in visualizer
    assert 'waveStyle: root.visualizerStyle === "waves"' in visualizer
    assert 'solidStyle: root.visualizerStyle === "solid"' in visualizer
    assert 'detailBars: root.visualizerStyle === "solid"' in visualizer
    assert "Math.max(32, Math.min(128," in visualizer
    assert "barInset: 0" in visualizer
    assert "active: root.enabled && root.playing" in visualizer
    assert "opacity: root.playing ? 1 : 0" in visualizer
    assert "Behavior on opacity" in visualizer
    assert "isPlaying" in visualizer


def test_the_solid_style_matches_compact_bars_growing_up() -> None:
    spectrum = contents(SPECTRUM)
    frag = contents(REPOSITORY_ROOT / "modules" / "music" / "spectrum.frag")
    visualizer = contents(VISUALIZER)

    assert "property bool solidStyle: false" in spectrum
    assert "property real solidWidthRatio: 0.70" in spectrum
    assert "property real solidRounding: 1.0" in spectrum
    assert "property real uSolidWidth: root.solidWidthRatio" in spectrum
    assert "property real uSolidRounding: root.solidRounding" in spectrum
    # Núcleo se dibuja por píxel en drawSolid.
    assert "vec4 drawSolid(vec2 pc)" in frag
    assert "float pitch = uW / n;" in frag
    assert "float barW = max(2.0, pitch * clamp(uSolidWidth, 0.1, 1.0));" in frag
    assert "if (level <= 0.01)" in frag
    assert "float sh = clamp(pow(level, 0.70) * 1.12, 0.0, 1.0);" in frag
    assert "float visibleH = max(barW * 0.5, sh * uH * 0.86);" in frag
    assert "float radius = barW * 0.5 * clamp(uSolidRounding, 0.0, 1.0);" in frag
    assert "float d = roundedBox(vec2(lx, pc.y - cy)," in frag
    assert "acc = drawSolid(pc);" in frag
    assert "opacity: root.styleOpacity" in visualizer
    assert "visible: root.spectrumStyle" in visualizer
    assert "active: root.enabled && root.playing && root.spectrumStyle" in visualizer


def test_the_solid_bars_use_one_independent_band_per_bar() -> None:
    """Cada barra sólida sale de su propia banda, sin interpolar una ola."""
    visualizer = contents(VISUALIZER)
    spectrum_math = contents(SPECTRUM_MATH)
    feed = contents(REPOSITORY_ROOT / "modules" / "music" / "spectrumfeed.py")

    assert "BARS = 128" in feed
    assert "var SOURCE_BARS = 128;" in spectrum_math
    assert "var BARS = 32;" in spectrum_math
    assert "function downmixLevels(" in spectrum_math
    assert "if (playing && source.length > count)" in spectrum_math
    assert "barCount: root.visualizerStyle === \"solid\"" in visualizer
    assert "? root.solidCount" in visualizer
    assert "detailBars: root.visualizerStyle === \"solid\"\n                ? 0" in visualizer
    assert "solidCount: musicSettingsStore.desktopVisualizerSolidCount" in contents(SHELL)


def test_the_spectrum_resamples_the_wide_bar_layout() -> None:
    spectrum = contents(SPECTRUM)
    visualizer = contents(VISUALIZER)

    assert "property int detailBars: 0" in spectrum
    assert "SpectrumMath.resampleLevels(root.levels, root.detailBars)" in spectrum
    assert "readonly property int rowBars" in spectrum
    assert "ShaderEffect {" in spectrum
    assert "anchors.fill: parent" in spectrum
    # El visualizador de fondo ocupa toda la franja y pega las barras al borde.
    assert "barInset: 0" in visualizer
    assert "barHeightRatio: 0.90" in visualizer
    assert "property real uInset: root.barInset" in spectrum


def test_the_settings_persist_the_background_visualizer() -> None:
    settings = contents(SETTINGS)

    assert "property bool desktopVisualizer: false" in settings
    assert 'property string desktopVisualizerStyle: "bars"' in settings
    assert "function setDesktopVisualizer(" in settings
    assert "function setDesktopVisualizerStyle(" in settings
    assert "function setDesktopVisualizerMode(" in settings
    assert "function setDesktopVisualizerSecondary(" in settings
    assert "adapter.desktopVisualizer = root.desktopVisualizer" in settings
    assert "adapter.desktopVisualizerStyle = root.desktopVisualizerStyle" in settings
    assert "adapter.desktopVisualizerSecondary = root.desktopVisualizerSecondary" in settings
    assert "onDesktopVisualizerSecondaryChanged: save()" in settings
    adapter = settings.split("JsonAdapter {", 1)[1]
    assert "property bool desktopVisualizer: false" in adapter
    assert 'property string desktopVisualizerStyle: "bars"' in adapter
    assert "property bool desktopVisualizerSecondary: true" in adapter
    assert "adapter.desktopVisualizer === true" in settings
    assert 'adapter.desktopVisualizerStyle === "waves"' in settings
    assert 'adapter.desktopVisualizerStyle === "solid"' in settings
    assert 'adapter.desktopVisualizerStyle === "swell"' in settings
    assert 'adapter.desktopVisualizerStyle === "led"' in settings
    assert 'adapter.desktopVisualizerStyle === "aurora"' in settings
    assert 'adapter.desktopVisualizerStyle === "embers"' in settings
    assert 'adapter.desktopVisualizerStyle === "sparkles"' in settings
    assert 'property string desktopVisualizerPosition: "bottom"' in adapter
    assert 'property string desktopVisualizerSize: "medium"' in adapter
    assert "adapter.desktopVisualizerPosition = root.desktopVisualizerPosition" in settings
    assert "adapter.desktopVisualizerSize = root.desktopVisualizerSize" in settings
    assert "function setDesktopVisualizerPosition(" in settings
    assert "function setDesktopVisualizerSize(" in settings
    assert 'value !== "solid"' in settings
    assert 'value !== "swell"' in settings
    assert 'value !== "led"' in settings
    assert 'value !== "aurora"' in settings
    assert 'value !== "embers"' in settings
    assert 'value !== "sparkles"' in settings
    assert 'desktopVisualizer\\":false' in settings
    assert "desktopVisualizerSecondary\\\":true" in settings


def test_two_visualizers_can_run_at_once_with_their_own_config() -> None:
    """Un segundo visualizador con estilo, posición y ajustes propios.

    El estado vive en music-panel.json con las claves del primero y el
    "2" tras `desktopVisualizer`; shell.qml crea un segundo grupo de
    ventanas con sus pantallas propias, y Diseño edita el visualizador
    elegido con el selector 1/2 del encabezado.
    """
    settings = contents(SETTINGS)
    adapter = settings.split("JsonAdapter {", 1)[1]
    shell = contents(SHELL)
    panel = contents(DESIGN_PANEL)

    # Estado propio del segundo visualizador.
    assert "property bool desktopVisualizer2: false" in settings
    assert 'property string desktopVisualizer2Style: "bars"' in settings
    assert "property bool desktopVisualizer2Secondary: true" in settings
    assert 'property string desktopVisualizer2Position: "bottom"' in settings
    assert "property real desktopVisualizer2Height: 0.20" in settings
    for knob in ("BarsCount", "SolidCount", "LedCount", "SegmentsCount",
                 "BarsThickness", "BarsRounding", "BarsOpacity",
                 "WavesThickness", "WavesOpacity", "SwellThickness",
                 "SwellOpacity", "SolidThickness", "SolidRounding",
                 "SolidOpacity", "SegmentsThickness", "SegmentsRounding",
                 "SegmentsOpacity", "LedThickness", "LedRounding",
                 "LedOpacity", "AuroraOpacity", "EmbersOpacity",
                 "SparklesOpacity"):
        assert f"desktopVisualizer2{knob}" in settings, knob
    assert "readonly property string desktopVisualizer2Mode:" in settings

    # Persistencia: adapter, guardado y lectura con los mismos guardas.
    assert "property bool desktopVisualizer2: false" in adapter
    assert 'property string desktopVisualizer2Style: "bars"' in adapter
    assert 'property string desktopVisualizer2Position: "bottom"' in adapter
    assert "adapter.desktopVisualizer2 = root.desktopVisualizer2" in settings
    assert "adapter.desktopVisualizer2Style = root.desktopVisualizer2Style" in settings
    assert "onDesktopVisualizer2StyleChanged: save()" in settings
    assert "onDesktopVisualizer2PositionChanged: save()" in settings
    assert "adapter.desktopVisualizer2 === true" in settings
    assert "adapter.desktopVisualizer2Secondary !== false" in settings
    assert 'adapter.desktopVisualizer2Style === "swell"' in settings
    assert 'adapter.desktopVisualizer2Position === "top"' in settings
    for setter in ("setDesktopVisualizer2", "setDesktopVisualizer2Secondary",
                   "setDesktopVisualizer2Position", "setDesktopVisualizer2Height",
                   "setDesktopVisualizer2BarCount", "setDesktopVisualizer2Appearance",
                   "setDesktopVisualizer2Style", "setDesktopVisualizer2Mode"):
        assert f"function {setter}(" in settings, setter
    assert 'value !== "swell"' in settings.split(
        "function setDesktopVisualizer2Mode", 1)[1]

    # Ventanas: un segundo Variants con pantallas y ajustes propios.
    assert "readonly property var desktopVisualizer2Screens" in shell
    assert "model: shellRoot.desktopVisualizer2Screens" in shell
    assert "enabled: musicSettingsStore.desktopVisualizer2" in shell
    assert "musicSettingsStore.desktopVisualizer2Secondary" in shell
    assert "visualizerStyle: musicSettingsStore.desktopVisualizer2Style" in shell
    assert "visualizerPosition: musicSettingsStore.desktopVisualizer2Position" in shell
    assert "visualizerHeight: musicSettingsStore.desktopVisualizer2Height" in shell
    assert "barsCount: musicSettingsStore.desktopVisualizer2BarsCount" in shell
    assert "sparklesOpacity: musicSettingsStore.desktopVisualizer2SparklesOpacity" in shell
    assert shell.count("delegate: DesktopVisualizer {") == 2

    # Panel: selector 1/2 y tarjetas que editan el visualizador elegido.
    assert 'property string configuring: "1"' in panel
    assert "readonly property var slotRows" in panel
    assert "readonly property bool editingSecond" in panel
    assert "headerAction: slotSegmented" in panel
    assert "value: root.configuring" in panel
    for setter in ("setDesktopVisualizer2Mode(", "setDesktopVisualizer2Secondary(",
                   "setDesktopVisualizer2Position(", "setDesktopVisualizer2Height(",
                   "setDesktopVisualizer2BarCount(", "setDesktopVisualizer2Appearance("):
        assert setter in panel, setter
    # Rediseño compacto: sin vista previa de monitores ni tarjeta Posición;
    # la posición vive dentro de Ajustes y Pantallas sólo lleva el interruptor.
    assert "root.slotStyle" not in panel
    assert 'title: "Posición"' not in panel
    assert "geometryCard" not in panel
    style_card = panel[panel.index("id: styleCard"):]
    assert 'text: "Posición"' in style_card
    assert "options: root.positionRows" in style_card
    assert "setDesktopVisualizer2Position(" in style_card


def test_design_category_offers_all_background_visualizer_styles() -> None:
    panel = contents(DESIGN_PANEL)

    # Los 14 estilos entran completos en una cuadrícula de 4 columnas.
    assert "columns: 4" in panel
    assert panel.count("ConfigCard {") == 3
    # El tamaño fijo ya no vive en el panel: la altura se ajusta con el
    # deslizador Altura de la tarjeta Ajustes.
    assert 'text: "Tamaño"' not in panel
    assert 'options: root.positionRows' in panel
    assert "root.sizeRows" not in panel
    for key in ('key: "bottom"', 'key: "top"', 'key: "left"', 'key: "right"'):
        assert key in panel
    for label in ('label: "Abajo"', 'label: "Arriba"',
                  'label: "Izquierda"', 'label: "Derecha"'):
        assert label in panel
    assert "setDesktopVisualizerPosition(" in panel
    assert "setDesktopVisualizerSize(" not in panel
    assert "setDesktopVisualizerHeight(" in panel
    assert "setDesktopVisualizerBarCount(" in panel
    for key in ('key: "off"', 'key: "bars"', 'key: "waves"', 'key: "solid"',
                'key: "segments"', 'key: "swell"', 'key: "led"',
                'key: "aurora"', 'key: "embers"', 'key: "sparkles"'):
        assert key in panel
    for label in (
        'label: "Silencio"',
        'label: "Escamas"',
        'label: "Mareas"',
        'label: "Núcleo"',
        'label: "Segmentos"',
        'label: "Oleaje"',
        'label: "LED"',
        'label: "Aurora"',
        'label: "Brasas"',
        'label: "Destellos"',
    ):
        assert label in panel
    assert 'title: "Visualizador de fondo"' in panel
    assert "root.desktopVisualizerRows" in panel
    assert "root.currentDesktopVisualizerMode" in panel
    assert "root.musicSettings.setDesktopVisualizerMode(" in panel
    assert "styleOption.modelData.key" in panel


def test_design_category_has_secondary_monitor_switch() -> None:
    panel = contents(DESIGN_PANEL)

    assert 'title: "Pantallas"' in panel
    assert "SettingSwitch {" in panel
    assert 'label: "Monitores secundarios"' in panel
    assert "root.showOnSecondary" in panel
    assert "root.musicSettings.setDesktopVisualizerSecondary(" in panel
    assert "!root.showOnSecondary" in panel
    assert "root.screenCount" in panel
    # La tarjeta Pantallas se queda en el interruptor (sin la vista previa
    # grande de monitores) para liberar alto para Ajustes.
    assert "Vista previa de los monitores" not in panel
    assert 'text: "Principal"' not in panel


def test_the_design_category_lives_in_the_submenu() -> None:
    menu = contents(SECOND_MENU)

    assert 'key: "diseno"' in menu
    assert 'label: "Diseño"' in menu
    assert 'root.category === "diseno"' in menu
    assert "designComponent" in menu
    assert "DesignPanel {" in menu
    assert "musicSettings: root.musicSettings" in menu
    # Las formas del visualizador de fondo ya no viven en Configs de
    # Caparazón Shell; la tarjeta Música se retiró por ahora y con ella el
    # selector compacto (vinilo/cassette), que queda en vinilo por defecto.
    configs = contents(PANEL)
    assert "desktopVisualizerRows" not in configs
    assert "setDesktopVisualizer" not in configs
    assert "setVisualizer" not in configs
    design = contents(DESIGN_PANEL)
    assert "setVisualizer" not in design
    assert 'title: "Modo compacto"' not in design


def test_the_sampler_is_shared_by_active_spectra() -> None:
    feed = contents(FEED)
    spectrum = contents(SPECTRUM)
    qmldir = contents(THEME_QMLDIR)

    assert "singleton SpectrumFeed 1.0 SpectrumFeed.qml" in qmldir
    assert "property int clients: 0" in feed
    assert "function acquire()" in feed
    assert "function release()" in feed
    assert "spectrumfeed.py" in feed
    assert "spectrumfeed[.]py" in feed
    assert "root.clients === 1" in feed
    assert "root.clients === 0" in feed
    assert "SpectrumFeed.acquire()" in spectrum
    assert "SpectrumFeed.release()" in spectrum


def test_the_resampling_does_not_scale_levels_as_bytes() -> None:
    """Los niveles ya vienen en 0..1: no se dividen otra vez entre 255."""
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    script = """
const fs = require("node:fs");
const vm = require("node:vm");
const path = process.argv[1];
const source = fs.readFileSync(path, "utf8")
    .replace(/^\\s*\\.pragma\\s+library\\s*$/m, "");
const context = vm.createContext({});
vm.runInContext(source, context);
const out = context.resampleLevels([0, 1], 3);
console.log(out.map((value) => Number(value.toFixed(6))).join(":"));
"""
    result = subprocess.run(  # noqa: S603
        [node, "-e", script, str(SPECTRUM_MATH)],
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    assert result.stdout.strip() == "0:0.5:1"


APPEARANCE = {
    "desktopVisualizerBarsThickness": ("0.78", "barsThickness"),
    "desktopVisualizerBarsRounding": ("0.28", "barsRounding"),
    "desktopVisualizerBarsOpacity": ("0.58", "barsOpacity"),
    "desktopVisualizerWavesThickness": ("0.90", "wavesThickness"),
    "desktopVisualizerWavesOpacity": ("0.86", "wavesOpacity"),
    "desktopVisualizerSwellThickness": ("0.72", "swellThickness"),
    "desktopVisualizerSwellOpacity": ("1.0", "swellOpacity"),
    "desktopVisualizerSolidThickness": ("0.70", "solidThickness"),
    "desktopVisualizerSolidRounding": ("1.0", "solidRounding"),
    "desktopVisualizerSolidOpacity": ("1.0", "solidOpacity"),
    "desktopVisualizerSegmentsThickness": ("0.70", "segmentsThickness"),
    "desktopVisualizerSegmentsRounding": ("1.0", "segmentsRounding"),
    "desktopVisualizerSegmentsOpacity": ("1.0", "segmentsOpacity"),
    "desktopVisualizerLedThickness": ("0.72", "ledThickness"),
    "desktopVisualizerLedRounding": ("0.0", "ledRounding"),
    "desktopVisualizerLedOpacity": ("1.0", "ledOpacity"),
    "desktopVisualizerAuroraOpacity": ("1.0", "auroraOpacity"),
    "desktopVisualizerEmbersOpacity": ("1.0", "embersOpacity"),
    "desktopVisualizerSparklesOpacity": ("1.0", "sparklesOpacity"),
    "desktopVisualizerGlassSwellThickness": ("0.72", "glassSwellThickness"),
    "desktopVisualizerGlassSwellOpacity": ("1.0", "glassSwellOpacity"),
    "desktopVisualizerGlassSolidThickness": ("0.70", "glassSolidThickness"),
    "desktopVisualizerGlassSolidRounding": ("1.0", "glassSolidRounding"),
    "desktopVisualizerGlassSolidOpacity": ("1.0", "glassSolidOpacity"),
    "desktopVisualizerGlassSegmentsThickness": ("0.70", "glassSegmentsThickness"),
    "desktopVisualizerGlassSegmentsRounding": ("1.0", "glassSegmentsRounding"),
    "desktopVisualizerGlassSegmentsOpacity": ("1.0", "glassSegmentsOpacity"),
}


def test_the_appearance_settings_persist_per_style() -> None:
    settings = contents(SETTINGS)
    adapter = settings.split("JsonAdapter {", 1)[1]

    for name, (default, key) in APPEARANCE.items():
        assert f"property real {name}: {default}" in settings, name
        assert f"property real {name}: {default}" in adapter, name
        assert f"adapter.{name} = root.{name}" in settings, name
        assert f"root.{name} = root.savedUnit(" in settings, name
        signal = "on" + name[0].upper() + name[1:] + "Changed: save()"
        assert signal in settings, name
        assert f'knob === "{key}"' in settings, key

    assert "function setDesktopVisualizerAppearance(knob, value)" in settings
    assert "function savedUnit(value, fallback, minimum)" in settings


def test_the_visualizer_applies_the_appearance_settings() -> None:
    visualizer = contents(VISUALIZER)
    spectrum = contents(SPECTRUM)
    frag = contents(REPOSITORY_ROOT / "modules" / "music" / "spectrum.frag")
    shell = contents(SHELL)

    assert "readonly property real styleOpacity:" in visualizer
    for name, (_, prop) in APPEARANCE.items():
        assert f"property real {prop}:" in visualizer, prop
        assert f"{prop}: musicSettingsStore.{name}" in shell, prop

    # Barras, sólidas y ondas reciben sus mandos propios.
    assert "barWidthRatio: root.visualizerStyle === \"bars\"" in visualizer
    assert "barRounding: root.visualizerStyle === \"bars\"" in visualizer
    assert "solidWidthRatio: root.solidThickness" in visualizer
    assert "solidRounding: root.solidRounding" in visualizer
    assert "waveAmplitude: Math.min(0.90, root.wavesThickness)" in visualizer
    assert "opacity: root.styleOpacity" in visualizer
    assert "thickness: root.swellThickness" in visualizer
    assert "opacity: root.swellOpacity" in visualizer
    assert "thickness: root.segmentsThickness" in visualizer
    assert "rounding: root.segmentsRounding" in visualizer
    assert "opacity: root.segmentsOpacity" in visualizer
    assert "thickness: root.ledThickness" in visualizer
    assert "rounding: root.ledRounding" in visualizer
    assert "opacity: root.ledOpacity" in visualizer
    assert "opacity: root.auroraOpacity" in visualizer
    assert "opacity: root.embersOpacity" in visualizer
    assert "opacity: root.sparklesOpacity" in visualizer

    assert "property real barWidthRatio: 0" in spectrum
    assert "property real barRounding: -1" in spectrum
    assert "property real solidWidthRatio: 0.70" in spectrum
    assert "property real solidRounding: 1.0" in spectrum
    assert "property real waveAmplitude: 0.9" in spectrum
    assert "property real uWidthRatio: root.barWidthRatio" in spectrum
    assert "property real uRounding: root.barRounding" in spectrum
    assert "property real uSolidWidth: root.solidWidthRatio" in spectrum
    assert "property real uSolidRounding: root.solidRounding" in spectrum
    assert "property real uWaveAmp: root.waveAmplitude" in spectrum
    # El shader traduce esos uniformes a hueco, anchura, radio y amplitud.
    assert "float pitch = contentW / n;" in frag
    assert "float gap = uWidthRatio > 0.0" in frag
    assert "float barW = uWidthRatio > 0.0" in frag
    assert "float radius = uRounding >= 0.0" in frag
    assert "float radius = barW * 0.5 * clamp(uSolidRounding, 0.0, 1.0);" in frag
    assert "float yc = uH - level * uH * uWaveAmp;" in frag


def test_the_design_panel_adjusts_the_active_style() -> None:
    panel = contents(DESIGN_PANEL)

    assert 'id: styleCard' in panel
    assert 'title: "Ajustes"' in panel
    assert "styleAdjustments" in panel
    assert "function applyAdjustment(row, value)" in panel
    assert "SettingSlider {" in panel
    assert "SettingSwitch {" in panel
    assert "Flickable {" in panel
    assert "onCommitted: (value) =>" in panel
    assert "root.applyAdjustment(" in panel
    assert "setDesktopVisualizerAppearance(" in panel
    assert '"Altura"' in panel
    assert '"Cantidad"' in panel
    assert '"Grosor"' in panel
    assert '"Redondeo"' in panel
    assert '"Transparencia"' in panel
    assert '"Sensibilidad"' in panel
    assert '"Ataque"' in panel
    assert '"Caída"' in panel
    assert '"Color propio"' in panel
    assert "invert: true" in panel
    assert "setDesktopVisualizerHeight(" in panel
    assert "setDesktopVisualizerBarCount(" in panel
    for count_key in ("barsCount", "solidCount", "ledCount", "segmentsCount"):
        assert f'"{count_key}"' in panel
    # Altura aparece para cualquier estilo activo; Cantidad en los de barras.
    assert panel.count('slider("height", "Altura",') == 1
    assert 'count("barsCount"' in panel
    assert 'count("solidCount"' in panel
    assert 'count("ledCount"' in panel
    assert 'count("segmentsCount"' in panel
    for _, (_, key) in APPEARANCE.items():
        assert f'"{key}"' in panel, key
    # El tablero conserva el alto mínimo y la tarjeta de ajustes hace scroll.
    assert "Math.max(512, root.height)" in panel
    assert "interactive: contentHeight > height" in panel


def test_the_height_and_bar_count_settings_persist() -> None:
    settings = contents(SETTINGS)
    adapter = settings.split("JsonAdapter {", 1)[1]

    assert "property real desktopVisualizerHeight: 0.20" in settings
    assert "property real desktopVisualizerHeight: 0.0" in adapter
    assert "adapter.desktopVisualizerHeight = root.desktopVisualizerHeight" in settings
    assert "onDesktopVisualizerHeightChanged: save()" in settings
    assert "function setDesktopVisualizerHeight(value)" in settings
    assert "Math.max(0.05, Math.min(0.40, v))" in settings

    for name, default in (
        ("desktopVisualizerBarsCount", "96"),
        ("desktopVisualizerSolidCount", "128"),
        ("desktopVisualizerLedCount", "56"),
        ("desktopVisualizerSegmentsCount", "64"),
    ):
        assert f"property int {name}: {default}" in settings
        assert f"property int {name}: {default}" in adapter
        assert f"adapter.{name} = root.{name}" in settings
        signal = "on" + name[0].upper() + name[1:] + "Changed: save()"
        assert signal in settings
    assert "function setDesktopVisualizerBarCount(knob, value)" in settings
    assert "Math.max(8, Math.min(128, n))" in settings
    assert "function savedCount(value, fallback, minimum, maximum)" in settings
    # Ficheros antiguos con small/medium/large deducen la altura.
    assert "adapter.desktopVisualizerSize === \"small\" ? 0.15" in settings
    assert "adapter.desktopVisualizerSize === \"large\" ? 0.25" in settings


def test_the_visualizer_receives_height_and_bar_counts() -> None:
    visualizer = contents(VISUALIZER)
    shell = contents(SHELL)

    assert "property real visualizerHeight: 0.20" in visualizer
    assert "property int barsCount: 96" in visualizer
    assert "property int solidCount: 128" in visualizer
    assert "property int ledCount: 56" in visualizer
    assert "property int segmentsCount: 64" in visualizer
    assert "visualizerHeight: musicSettingsStore.desktopVisualizerHeight" in shell
    assert "barsCount: musicSettingsStore.desktopVisualizerBarsCount" in shell
    assert "solidCount: musicSettingsStore.desktopVisualizerSolidCount" in shell
    assert "ledCount: musicSettingsStore.desktopVisualizerLedCount" in shell
    assert "segmentsCount: musicSettingsStore.desktopVisualizerSegmentsCount" in shell
    assert "Math.max(0.05," in visualizer
    assert "Math.min(0.40, root.visualizerHeight)" in visualizer
    assert "? root.barsCount" in visualizer
    assert "? root.solidCount" in visualizer
    assert "columns: root.ledCount" in visualizer
    assert "columns: root.segmentsCount" in visualizer


def test_the_styles_leave_breathing_room_at_max_height() -> None:
    """Con la altura al máximo ninguna forma debe cortarse en el borde."""
    visualizer = contents(VISUALIZER)
    spectrum = contents(SPECTRUM)
    spectrum_frag = contents(REPOSITORY_ROOT / "modules" / "music" / "spectrum.frag")
    led = contents(REPOSITORY_ROOT / "modules" / "music" / "led.frag")
    segments = contents(REPOSITORY_ROOT / "modules" / "music" / "segments.frag")
    swell = contents(REPOSITORY_ROOT / "modules" / "music" / "SwellVisualizer.qml")
    aurora = contents(REPOSITORY_ROOT / "modules" / "music" / "aurora.frag")

    assert "barHeightRatio: 0.90" in visualizer
    assert "property real uBarHeightRatio: root.barHeightRatio" in spectrum
    assert "float barH = max(2.0, level * uH * uBarHeightRatio);" in spectrum_frag
    assert "float visibleH = max(barW * 0.5, sh * uH * 0.86);" in spectrum_frag
    assert "float usableH = uH * 0.88;" in led
    assert "float maxH = uH * 0.86;" in segments
    assert "Math.min(0.90, root.thickness)" in swell
    assert "Math.min(0.90, root.wavesThickness)" in visualizer
    assert "float fit = reach > 0.0" in aurora
    assert "min(1.0, min((centerY - pad) / reach," in aurora
    assert "float sc = max(0.12, fit);" in aurora

def test_new_styles_are_settings_wired_and_rendered() -> None:
    settings = contents(SETTINGS)
    shell = contents(SHELL)
    visualizer = contents(VISUALIZER)
    panel = contents(DESIGN_PANEL)
    icon = contents(REPOSITORY_ROOT / "modules" / "secondmenu" / "ConfigIcon.qml")
    adapter = settings.split("JsonAdapter {", 1)[1]

    new = {
        "rain": ("RainVisualizer", "density", "RainDensity", "rainDensity",
                 "rainOpacity"),
        "scope": ("ScopeVisualizer", "thickness", "ScopeThickness",
                  "scopeThickness", "scopeOpacity"),
        "lava": ("LavaVisualizer", "scale", "LavaScale", "lavaScale",
                 "lavaOpacity"),
        "retrowave": ("RetrowaveVisualizer", "speed", "RetrowaveSpeed",
                      "retrowaveSpeed", "retrowaveOpacity"),
    }
    for key, (component, child_prop, settings_suffix, prop, opacity) in new.items():
        # Estilo aceptado en setters, guardas y carga de los dos slots.
        assert f'value !== "{key}"' in settings
        assert f'adapter.desktopVisualizerStyle === "{key}"' in settings
        assert f'adapter.desktopVisualizer2Style === "{key}"' in settings
        # Persistencia de sus mandos y opacidad.
        for suffix in (settings_suffix,
                       "RainSpeed" if key == "rain" else
                       "LavaSpeed" if key == "lava" else None):
            if suffix is None:
                continue
            assert f"desktopVisualizer{suffix}" in settings
            assert f"desktopVisualizer2{suffix}" in settings
            assert f"property " in adapter and f"desktopVisualizer{suffix}" in adapter
        assert f"property real {prop}:" in visualizer
        assert f"{child_prop}: root.{prop}" in visualizer
        assert f"opacity: root.{opacity}" in visualizer
        assert f"{component} {{" in visualizer
        assert f"{prop}: musicSettingsStore.desktopVisualizer" in shell
        assert f"{prop}: musicSettingsStore.desktopVisualizer2" in shell
        assert f'key: "{key}"' in panel
        assert f'icon: "{key}"' in panel
        assert f'root.kind === "{key}"' in icon
        assert f'root.visualizerStyle === "{key}"' in visualizer


def test_common_visualizer_improvements_persist_and_wire() -> None:
    settings = contents(SETTINGS)
    shell = contents(SHELL)
    visualizer = contents(VISUALIZER)
    panel = contents(DESIGN_PANEL)
    adapter = settings.split("JsonAdapter {", 1)[1]

    for suffix, default in (
        ("Gain", "1.0"), ("Attack", "0.45"), ("Release", "0.35"),
        ("UseCustomColor", "false"), ("CustomColor", "#ff7a5c"),
    ):
        name = "desktopVisualizer" + suffix
        assert f"{name}:" in settings, name
        assert f"{name}:" in adapter, name
        assert f"adapter.{name} = root.{name}" in settings, name
        signal = "on" + name[0].upper() + name[1:] + "Changed: save()"
        assert signal in settings, signal
        assert f"desktopVisualizer2{suffix}:" in settings
        assert f"desktopVisualizer2{suffix}:" in adapter
    assert "property real desktopVisualizerGain: 1.0" in settings
    assert "property bool desktopVisualizerUseCustomColor: false" in settings
    assert 'property string desktopVisualizerCustomColor: "#ff7a5c"' in settings

    # Todos los visualizadores reciben las mejoras comunes.
    assert "property real gain: 1.0" in visualizer
    assert "property real attack: 0.45" in visualizer
    assert "property real release: 0.35" in visualizer
    assert "property bool useCustomColor: false" in visualizer
    assert 'property color customColor: "#ff7a5c"' in visualizer
    for block in ("Spectrum {", "SwellVisualizer {", "SegmentsVisualizer {",
                  "LedVisualizer {", "SparklesVisualizer {", "AuroraVisualizer {",
                  "EmbersVisualizer {"):
        chunk = visualizer.split(block, 1)[1].split("}", 1)[0]
        assert "gain: root.gain" in chunk, block
        assert "attack: root.attack" in chunk, block
        assert "release: root.release" in chunk, block
        assert "useCustomColor: root.useCustomColor" in chunk, block
        assert "customColor: root.customColor" in chunk, block
    for key in ("gain", "attack", "release", "useCustomColor", "customColor"):
        assert f"{key}: musicSettingsStore.desktopVisualizer" in shell, key
        assert f"{key}: musicSettingsStore.desktopVisualizer2" in shell, key
    # La UI expone sensibilidad, ataque/caída, color propio y su selector:
    # el ShellColorPicker dentro del panel (el mismo del filo de la shell),
    # sin atajos sueltos de tono ni selector nativo.
    for token in ('"Sensibilidad"', '"Ataque"', '"Caída"',
                  '"Color propio"', '"customColor"', '"useCustomColor"',
                  'kind: "picker"', "visualizerColorPicker",
                  "ShellColorPicker {", "Elegir…"):
        assert token in panel, token
    assert 'row.kind === "picker"' in panel
    assert "visualizerColorPicker.open(" in panel
    for removed in ("import QtQuick.Dialogs", "customColorPresets",
                    "colorHue", "hslToHex", "customHue",
                    "kind: \"swatches\"", "kind: \"hue\""):
        assert removed not in panel, removed
    assert 'knob === "gain"' in settings
    assert 'knob === "attack"' in settings
    assert 'knob === "release"' in settings
    assert 'knob === "useCustomColor"' in settings
    assert 'knob === "customColor"' in settings


def test_aurora_settings_for_thickness_ribbons_and_speed() -> None:
    settings = contents(SETTINGS)
    adapter = settings.split("JsonAdapter {", 1)[1]
    visualizer = contents(VISUALIZER)
    shell = contents(SHELL)
    panel = contents(DESIGN_PANEL)

    for name, default in (
        ("desktopVisualizerAuroraThickness", "1.0"),
        ("desktopVisualizerAuroraRibbons", "3"),
        ("desktopVisualizerAuroraSpeed", "1.0"),
    ):
        assert f"property " in settings and f"{name}: {default}" in settings, name
        assert f"{name}: {default}" in adapter, name
        assert f"adapter.{name} = root.{name}" in settings, name
        signal = "on" + name[0].upper() + name[1:] + "Changed: save()"
        assert signal in settings, signal
        assert f"desktopVisualizer2{name[len('desktopVisualizer'):]}" in settings
    for prop, suffix in (("thickness", "Thickness"), ("ribbons", "Ribbons"),
                         ("speed", "Speed")):
        assert f"property " in visualizer
        assert f"{prop}: root.aurora{suffix[0].upper() + suffix[1:]}" in visualizer
        assert f"aurora{prop[0].upper() + prop[1:]}: musicSettingsStore.desktopVisualizerAurora{suffix[0].upper() + suffix[1:]}" in shell
        assert f"aurora{prop[0].upper() + prop[1:]}: musicSettingsStore.desktopVisualizer2Aurora{suffix[0].upper() + suffix[1:]}" in shell
    for token in ('"auroraThickness"', '"auroraRibbons"', '"auroraSpeed"',
                  '"Cintas"', '"Velocidad"'):
        assert token in panel, token
    assert 'knob === "auroraThickness"' in settings
    assert 'knob === "auroraRibbons"' in settings
    assert 'knob === "auroraSpeed"' in settings


def test_the_glass_visualizers_persist_their_own_knobs() -> None:
    settings = contents(SETTINGS)
    adapter = settings.split("JsonAdapter {", 1)[1]
    shell = contents(SHELL)
    visualizer = contents(VISUALIZER)
    panel = contents(DESIGN_PANEL)

    for slot in ("", "2"):
        prefix = f"desktopVisualizer{slot}"
        upper = prefix[0].upper() + prefix[1:]
        # Cantidad de columnas.
        for suffix, default in (("GlassSolidCount", "128"),
                                ("GlassSegmentsCount", "64")):
            name = f"{prefix}{suffix}"
            assert f"property int {name}: {default}" in settings, name
            assert f"property int {name}: {default}" in adapter, name
            assert f"adapter.{name} = root.{name}" in settings, name
            assert f"on{upper}{suffix}Changed: save()" in settings, name
            assert f"root.{name} = root.savedCount(" in settings, name
        # Filas, picos y espejo de Segmentos Cristal.
        name = f"{prefix}GlassSegmentsRows"
        assert f"property int {name}: 8" in settings, name
        assert f"property int {name}: 8" in adapter, name
        assert f"adapter.{name} = root.{name}" in settings, name
        assert f"on{upper}GlassSegmentsRowsChanged: save()" in settings, name
        assert f"root.{name} = root.savedCount(" in settings, name
        for suffix in ("GlassSegmentsPeaks", "GlassSegmentsMirror"):
            name = f"{prefix}{suffix}"
            assert f"property bool {name}: false" in settings, name
            assert f"property bool {name}: false" in adapter, name
            assert f"adapter.{name} = root.{name}" in settings, name
            assert f"on{upper}{suffix}Changed: save()" in settings, name
            assert f"adapter.{name} === true" in settings, name
        # Estilos nuevos reconocidos por los setters y al cargar.
        for style in ("glassSwell", "glassSolid", "glassSegments"):
            assert f'adapter.{prefix}Style === "{style}" ? "{style}"' in settings
            assert f'value !== "{style}"' in settings
        # Visualizador y shell: mandos propios de cada ranura.
        assert f"glassSolidCount: musicSettingsStore.{prefix}GlassSolidCount" in shell
        assert f"glassSegmentsCount: musicSettingsStore.{prefix}GlassSegmentsCount" in shell
        for knob in ("GlassSwellThickness", "GlassSwellOpacity",
                     "GlassSolidThickness", "GlassSolidRounding",
                     "GlassSolidOpacity", "GlassSegmentsThickness",
                     "GlassSegmentsRounding", "GlassSegmentsOpacity",
                     "GlassSegmentsRows", "GlassSegmentsPeaks",
                     "GlassSegmentsMirror"):
            shell_line = knob[0].lower() + knob[1:]
            assert (f"{shell_line}: musicSettingsStore."
                    f"{prefix}{knob}") in shell, (prefix, knob)

    # Propiedades y uniformes en DesktopVisualizer.
    assert "readonly property real styleOpacity:" in visualizer
    for line in (
        ': root.visualizerStyle === "glassSwell" ? root.glassSwellOpacity',
        ': root.visualizerStyle === "glassSolid" ? root.glassSolidOpacity',
        ': root.visualizerStyle === "glassSegments" ? root.glassSegmentsOpacity',
        "property int glassSolidCount: 128",
        "property int glassSegmentsCount: 64",
        "property int glassSegmentsRows: 8",
        "property bool glassSegmentsPeaks: false",
        "property bool glassSegmentsMirror: false",
        "property real glassSwellThickness: 0.72",
        "property real glassSolidThickness: 0.70",
        "property real glassSolidRounding: 1.0",
        "property real glassSegmentsThickness: 0.70",
        "property real glassSegmentsRounding: 1.0",
    ):
        assert line in visualizer, line

    # Setter de cantidad y knobs de apariencia para ambos ranuras.
    assert "knob === \"glassSolidCount\"" in settings
    assert "knob === \"glassSegmentsCount\"" in settings
    assert settings.count("knob === \"glassSolidCount\"") == 2
    assert settings.count("knob === \"glassSegmentsCount\"") == 2
    for key in ("glassSwellThickness", "glassSwellOpacity",
                "glassSolidThickness", "glassSolidRounding",
                "glassSolidOpacity", "glassSegmentsThickness",
                "glassSegmentsRounding", "glassSegmentsOpacity",
                "glassSegmentsRows", "glassSegmentsPeaks",
                "glassSegmentsMirror"):
        assert f'knob === "{key}"' in settings, key
        assert f'"{key}"' in panel, key
    for suffix in ("GlassSegmentsPeaks", "GlassSegmentsMirror"):
        assert f'suffix === "{suffix}"' in settings, suffix
    assert settings.count('suffix === "GlassSolidCount"') == 2
    assert settings.count('suffix === "GlassSegmentsCount"') == 2
    assert settings.count('suffix === "GlassSegmentsRows"') == 2

    # Diseño enruta las cantidades de cristal al setter de columnas y ofrece
    # los tres estilos en la cuadrícula.
    assert 'row.key === "glassSolidCount"' in panel
    assert 'row.key === "glassSegmentsCount"' in panel
    assert 'count("glassSolidCount"' in panel
    assert 'count("glassSegmentsCount"' in panel
    assert 'count("glassSegmentsRows"' in panel
    for style in ("glassSwell", "glassSolid", "glassSegments"):
        assert f'if (style === "{style}")' in panel


def test_the_second_visualizer_can_mirror_the_first_except_position() -> None:
    """El visualizador 2 puede compartir la configuración del 1.

    La opción se persiste y sincroniza en vivo estilo, pantallas, altura y
    apariencia del primero sobre el segundo; la posición y el encendido de
    cada uno siguen siendo independientes.
    """
    settings = contents(SETTINGS)
    adapter = settings.split("JsonAdapter {", 1)[1]
    panel = contents(DESIGN_PANEL)

    assert "property bool desktopVisualizer2UseFirst: false" in settings
    assert "property bool desktopVisualizer2UseFirst: false" in adapter
    assert "adapter.desktopVisualizer2UseFirst = root.desktopVisualizer2UseFirst" in settings
    assert "onDesktopVisualizer2UseFirstChanged: save()" in settings
    assert "adapter.desktopVisualizer2UseFirst === true" in settings
    assert "function setDesktopVisualizer2UseFirst(" in settings

    sync = settings[settings.index("function syncVisualizer2FromFirst()"):
                    settings.index("function save()")]
    for suffix in ("Style", "Secondary", "Height", "BarsCount",
                   "BarsOpacity", "UseCustomColor", "CustomColor",
                   "LedRows", "LedPeaks", "AuroraThickness",
                   "RetrowaveOpacity", "GlassSegmentsMirror"):
        assert f"root.desktopVisualizer2{suffix} = root.desktopVisualizer{suffix}" in sync
    # La posición y el encendido no se copian.
    assert "root.desktopVisualizer2Position =" not in sync
    assert "root.desktopVisualizer2 =" not in sync
    assert "if (root.desktopVisualizer2UseFirst)\n            root.syncVisualizer2FromFirst();" in settings

    # Los setters del segundo redirigen al primero cuando está el espejo.
    for setter in ("setDesktopVisualizerSecondary(", "setDesktopVisualizerHeight(",
                   "setDesktopVisualizerBarCount(", "setDesktopVisualizerStyle(",
                   "setDesktopVisualizerAppearance("):
        assert f"root.{setter}" in settings
    second = settings[settings.index("function setDesktopVisualizer2Secondary("):
                      settings.index("function save()")]
    assert "if (root.desktopVisualizer2UseFirst)" in second
    assert "function setDesktopVisualizer2Position(" in second
    assert "root.desktopVisualizer2Position = value" in second

    # Interruptor en Diseño, visible sólo al editar el visualizador 2.
    assert "readonly property bool mirrorFirst" in panel
    assert 'label: "Usar ajustes del visualizador 1"' in panel
    assert "visible: root.editingSecond" in panel
    assert "setDesktopVisualizer2UseFirst(" in panel
    assert "root.mirrorFirst" in panel

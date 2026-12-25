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
    visualizer = contents(VISUALIZER)
    solid = spectrum.split("id: solidBars", 1)[1].split(
        "id: sideBars", 1
    )[0]

    assert "property bool solidStyle: false" in spectrum
    assert "visible: root.solidStyle && root.hasActivity" in solid
    assert "readonly property int totalBars: Math.max(1, root.rowBars)" in solid
    assert "readonly property real barWidth: Math.max(2, pitch * 0.70)" in solid
    assert "visible: level > 0.01" in solid
    assert "SpectrumMath.sideHeight(level)" in solid
    assert "height: visibleHeight + width / 2" in solid
    assert "y: solidBars.height - visibleHeight" in solid
    assert "radius: width / 2" in solid
    assert "SpectrumMath.sideOpacity" not in solid
    assert "opacity:" not in solid
    assert 'root.visualizerStyle === "solid" ? 1.0 : 0.58' in visualizer
    assert "visible: !root.waveStyle && !root.symmetric && !root.solidStyle" in spectrum
    assert "&& root.hasActivity" in spectrum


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
    assert "SpectrumMath.SOURCE_BARS" in visualizer
    assert "barCount: root.visualizerStyle === \"solid\"" in visualizer
    assert "detailBars: root.visualizerStyle === \"solid\"\n                ? 0" in visualizer


def test_the_spectrum_resamples_the_wide_bar_layout() -> None:
    spectrum = contents(SPECTRUM)

    assert "property int detailBars: 0" in spectrum
    assert "SpectrumMath.resampleLevels(root.levels, root.detailBars)" in spectrum
    assert "readonly property int rowBars" in spectrum
    assert "anchors.bottom: parent.bottom" in spectrum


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


def test_design_category_offers_all_background_visualizer_styles() -> None:
    panel = contents(DESIGN_PANEL)

    assert 'text: "Posición"' in panel
    assert 'text: "Tamaño"' in panel
    assert 'options: root.positionRows' in panel
    assert 'options: root.sizeRows' in panel
    for key in ('key: "bottom"', 'key: "top"', 'key: "left"', 'key: "right"',
                'key: "small"', 'key: "medium"', 'key: "large"'):
        assert key in panel
    for label in ('label: "Abajo"', 'label: "Arriba"',
                  'label: "Izquierda"', 'label: "Derecha"',
                  'label: "Pequeño"', 'label: "Mediano"', 'label: "Grande"'):
        assert label in panel
    assert "setDesktopVisualizerPosition(" in panel
    assert "setDesktopVisualizerSize(" in panel
    for key in ('key: "off"', 'key: "bars"', 'key: "waves"', 'key: "solid"',
                'key: "swell"', 'key: "led"', 'key: "aurora"', 'key: "embers"',
                'key: "sparkles"'):
        assert key in panel
    for label in (
        'label: "Silencio"',
        'label: "Escamas"',
        'label: "Mareas"',
        'label: "Núcleo"',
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


def test_the_design_category_lives_in_the_submenu() -> None:
    menu = contents(SECOND_MENU)

    assert 'key: "diseno"' in menu
    assert 'label: "Diseño"' in menu
    assert 'root.category === "diseno"' in menu
    assert "designComponent" in menu
    assert "DesignPanel {" in menu
    assert "musicSettings: root.musicSettings" in menu
    # Las formas del visualizador de fondo ya no viven en Configs de
    # Caparazón Shell; el compacto (vinilo/cassette) se queda allí.
    configs = contents(PANEL)
    assert "desktopVisualizerRows" not in configs
    assert "setDesktopVisualizer" not in configs
    assert "setVisualizer" in configs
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

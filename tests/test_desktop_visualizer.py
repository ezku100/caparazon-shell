"""Contrato del visualizador de audio de fondo de Caparazón Shell.

El visualizador ocupa el monitor completo en una capa layer-shell por encima
del wallpaper y por debajo de ventanas, barra y dock: transparente,
click-through y sin zona exclusiva, para que los 16 estilos del port de Ryoku
(``modules/music/visualizer``) no se recorten en una franja artificial. Se
elige y configura en Configs -> Música, persiste todas sus perillas en
``~/.cache/caparazon/music-panel.json`` y comparte el sampler de cava con el
modo compacto y Marea.
"""

from __future__ import annotations

import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
MUSIC = REPOSITORY_ROOT / "modules" / "music"
VISUALIZER = MUSIC / "DesktopVisualizer.qml"
ENGINE = MUSIC / "visualizer"
SETTINGS = MUSIC / "MusicSettings.qml"
SPECTRUM = MUSIC / "Spectrum.qml"
FEED = REPOSITORY_ROOT / "theme" / "SpectrumFeed.qml"
THEME_QMLDIR = REPOSITORY_ROOT / "theme" / "qmldir"
SHELL = REPOSITORY_ROOT / "shell.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"
VIZ_CATALOG = ENGINE / "lib" / "viz.js"


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_the_visualizer_engine_files_exist() -> None:
    for name in (
        "VisualizerView.qml",
        "VisualizerMotion.qml",
        "VisualizerAuraMotion.qml",
        "VisualizerFeed.qml",
        "SpectrumField.qml",
        "AuraField.qml",
        "VizItem.qml",
        "VizHexField.qml",
        "qmldir",
        "lib/spectrum.js",
        "lib/place.js",
        "lib/aura.js",
        "lib/color.js",
        "lib/viz.js",
        "shaders/spectrum.frag",
        "shaders/spectrum.frag.qsb",
        "shaders/aura.frag",
        "shaders/aura.frag.qsb",
    ):
        path = ENGINE / name
        assert path.is_file(), f"falta {path}"
        assert path.stat().st_size > 0, f"{path} está vacío"


def test_the_visualizer_covers_the_whole_screen_without_a_strip() -> None:
    visualizer = contents(VISUALIZER)
    shell = contents(SHELL)

    assert "PanelWindow {" in visualizer
    for edge in ("top", "left", "right", "bottom"):
        assert f"{edge}: true" in visualizer
    assert "heightFraction" not in visualizer
    assert "implicitWidth: root.screen ? root.screen.width : 1920" in visualizer
    assert "implicitHeight: root.screen ? root.screen.height : 1080" in visualizer
    assert "exclusiveZone: -2" in visualizer
    assert "exclusionMode: ExclusionMode.Ignore" not in visualizer
    assert "focusable: false" in visualizer
    assert "WlrLayershell.keyboardFocus: WlrKeyboardFocus.None" in visualizer
    assert 'color: "transparent"' in visualizer
    assert "mask: Region {" in visualizer
    assert "width: 0" in visualizer
    assert "height: 0" in visualizer
    assert "WlrLayershell.layer: WlrLayer.Bottom" in visualizer
    assert "WlrLayer.Background" not in visualizer
    assert 'WlrLayershell.namespace: "utility"' in visualizer
    assert "required property var modelData" in visualizer
    # La ventana se monta entera con el motor nuevo, no con la franja de
    # Spectrum.qml.
    assert "import \"visualizer\"" in visualizer
    assert "VisualizerView {" in visualizer
    assert "anchors.fill: parent" in visualizer
    assert "Spectrum {" not in visualizer
    assert "isPlaying" not in visualizer  # en silencio manda idleWave, no MPRIS

    assert 'import "modules/music"' in shell
    assert "MusicSettings {" in shell
    assert "DesktopVisualizer {" in shell
    assert "settings: musicSettingsStore" in shell
    # Una instancia por pantalla; el monitor principal o todos según ajuste.
    assert "readonly property var desktopVisualizerScreens" in shell
    assert "model: shellRoot.desktopVisualizerScreens" in shell
    assert "screen: modelData" in shell
    assert "desktopVisualizerSecondary" in shell
    assert "musicSettingsStore.loaded" in shell
    assert "musicSettingsStore.desktopVisualizer" in shell
    assert "Quickshell.screens.length > 0" in shell


def test_the_visualizer_lives_above_wallpaper_and_behind_panels() -> None:
    visualizer = contents(VISUALIZER)

    # Bottom queda sobre Background (wallpaper) y debajo de Top/Overlay.
    assert "WlrLayershell.layer: WlrLayer.Bottom" in visualizer


def test_the_settings_persist_the_background_visualizer_and_legacy_styles() -> None:
    settings = contents(SETTINGS)

    assert "property bool desktopVisualizer: false" in settings
    assert 'property string desktopVisualizerStyle: "bars"' in settings
    assert "property bool desktopVisualizerSecondary: true" in settings
    assert "function setDesktopVisualizer(" in settings
    assert "function setDesktopVisualizerStyle(" in settings
    assert "function setDesktopVisualizerMode(" in settings
    assert "function setDesktopVisualizerSecondary(" in settings
    assert "function canonicalStyle(" in settings
    assert 'if (value === "waves")' in settings
    assert 'return "wave"' in settings
    assert 'if (value === "solid")' in settings
    assert 'return "bars"' in settings
    assert 'if (value === "circle")' in settings
    assert 'return "orb"' in settings
    assert "adapter.desktopVisualizer = root.desktopVisualizer" in settings
    assert "adapter.desktopVisualizerStyle = root.desktopVisualizerStyle" in settings
    assert "adapter.desktopVisualizerSecondary = root.desktopVisualizerSecondary" in settings
    adapter = settings.split("JsonAdapter {", 1)[1]
    assert "property bool desktopVisualizer: false" in adapter
    assert 'property string desktopVisualizerStyle: "bars"' in adapter
    assert "adapter.desktopVisualizer === true" in settings
    assert "adapter.desktopVisualizerStyle" in settings
    assert "root.setDesktopVisualizerStyle(style)" in settings
    assert "function save(" in settings
    assert "file.writeAdapter()" in settings
    assert "objectName" not in adapter
    assert 'desktopVisualizer\\":false' in settings


def test_configs_offer_the_16_styles_and_all_visualizer_controls() -> None:
    panel = contents(PANEL)
    catalog = contents(VIZ_CATALOG)

    # Los 16 estilos canónicos están en el catálogo y la UI los pinta desde él.
    for key in ("bars", "split", "dots", "segments", "wave", "ribbon",
                "curtain", "line", "helix", "sparks", "frame", "radial",
                "orb", "spiral", "petals", "aura"):
        assert f'key: "{key}"' in catalog
    assert "readonly property var desktopVisualizerRows: Viz.styles" in panel
    assert "model: root.desktopVisualizerRows" in panel
    # Tarjeta propia a ancho completo, fácil de encontrar en Configs.
    assert "ConfigCard {" in panel
    assert "id: visualizerCard" in panel
    assert 'title: "Visualizador de audio"' in panel
    assert 'text: "Estilo y ajustes"' in panel
    assert 'label: "Visualizador de fondo"' in panel
    assert "root.musicSettings.setDesktopVisualizer(" in panel
    assert "!root.musicSettings.desktopVisualizer" in panel
    assert "setDesktopVisualizerStyle(" in panel
    # Secciones y controles clave del bloque de música.
    for text in (
        'text: "Estilo"',
        'text: "Colocación"',
        'text: "Color"',
        'text: "Reproducción"',
        'text: "Forma"',
        'text: "Campo"',
        'label: "Ancho"',
        'label: "Alto"',
        'label: "Giro"',
        'label: "Bandas"',
        'label: "Esquinas"',
        'label: "Segmentos"',
        'label: "Grosor"',
        'text: "Crecimiento"',
        'label: "Rotación"',
        'label: "Reflejo"',
        'label: "Brillo"',
        'label: "Ganancia"',
        'label: "Suavizado"',
        'label: "Inclinación X"',
        'label: "Inclinación Y"',
        'text: "Nivelar inclinación"',
        'label: "Onda en silencio"',
        'text: "Fotogramas"',
        'label: "Adaptativo"',
        'label: "Degradado"',
        'label: "Color base"',
        'label: "Segundo color"',
        'label: "Campo 2"',
        'label: "Campo 3"',
        'text: "Seguir la paleta del tema"',
        'text: "Espejo"',
        'text: "Picos"',
        'text: "Voltear"',
        'label: "Movimiento"',
        'label: "Material"',
        'label: "Efecto"',
        'label: "Modo de color"',
        'label: "Flujo"',
        'label: "Perfil"',
        'label: "Alcance"',
        'label: "Tramo"',
        'label: "Desvanecido"',
        'label: "Radio de esquina"',
        'label: "Mezcla de esquina"',
        'label: "Fuerza del efecto"',
        'label: "Deriva de color"',
        'label: "Opacidad del campo"',
        'label: "Opacidad del cuerpo"',
        'label: "Cresta"',
        'label: "Difusión del brillo"',
        'label: "Rango de audio"',
        'label: "Ancho del cuerpo"',
        'label: "Detalle"',
        'label: "Impulso de graves"',
        'label: "Impulso de agudos"',
        'label: "Golpe transitorio"',
        'label: "Brillo de golpe"',
        'label: "Compresión"',
        'label: "Sensibilidad"',
        'label: "Velocidad de movimiento"',
        'label: "Deriva en reposo"',
        'label: "Ataque"',
        'label: "Caída"',
        'label: "Acento del perfil"',
    ):
        assert text in panel, f"falta el control {text!r} en Configs > Visualizador de audio"
    # Botones de colocación de Ryoku.
    for label in ("Centro", "Cuadrado", "Ancho completo", "Arriba", "Medio", "Abajo"):
        assert f'label: "{label}"' in panel
    # Las filas que no aplican se ocultan como en Ryoku.
    assert "visible: !root.vizAura" in panel
    assert "visible: root.vizAura" in panel
    assert "visible: root.vizShapeSet" in panel
    assert "visible: root.vizGrowSet" in panel
    assert "visible: root.vizPolarSet" in panel
    assert "visible: root.vizSegSet" in panel
    assert "visible: root.vizReflSet" in panel
    assert "visible: root.vizBloomSet" in panel
    # La tarjeta crece con su contenido y el Flickable del panel no recorta.
    assert "height: implicitHeight" in panel
    assert "contentHeight: body.implicitHeight" in panel
    # El modo compacto (Vinilo/Cassette) sigue en la misma tarjeta.
    assert "root.musicSettings.setVisualizer(musicOption.modelData.key)" in panel
    assert "model: root.visualizerRows" in panel


def test_the_sampler_is_shared_by_active_spectra() -> None:
    feed = contents(FEED)
    spectrum = contents(SPECTRUM)
    engine_feed = contents(ENGINE / "VisualizerFeed.qml")
    qmldir = contents(THEME_QMLDIR)

    assert "singleton SpectrumFeed 1.0 SpectrumFeed.qml" in qmldir
    assert "property int clients: 0" in feed
    assert "function acquire()" in feed
    assert "function release()" in feed
    assert "caparazon-spectrumfeed" in feed
    assert "python3" not in feed
    assert "root.clients === 1" in feed
    assert "root.clients === 0" in feed
    assert "SpectrumFeed.acquire()" in spectrum
    assert "SpectrumFeed.release()" in spectrum
    assert "SpectrumFeed.acquire()" in engine_feed
    assert "SpectrumFeed.release()" in engine_feed
    assert "waves.json" in engine_feed
    assert "property list<int> spec" in engine_feed
    assert 'import "../../../theme"' in engine_feed


def test_the_compact_and_marea_visualizers_stay_intact() -> None:
    """El port no toca Spectrum.qml: compacto y Marea conservan su contrato."""
    spectrum = contents(SPECTRUM)
    assert "property bool symmetric: false" in spectrum
    assert "property bool mareaStyle: false" in spectrum
    assert "property bool solidStyle: false" in spectrum
    assert "SpectrumMath.nextLevels(" in spectrum
    assert "interval: 33" in spectrum
    assert "id: mareaShape" in spectrum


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
        [node, "-e", script, str(MUSIC / "SpectrumMath.js")],
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    assert result.stdout.strip() == "0:0.5:1"

def test_the_design_category_keeps_rayos_and_niri_wiring() -> None:
    menu = contents(REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml")
    design = contents(REPOSITORY_ROOT / "modules" / "secondmenu" / "DesignPanel.qml")
    view = contents(ENGINE / "VisualizerView.qml")
    lightning = contents(MUSIC / "LightningSpectrum.qml")

    assert 'key: "diseno"' in menu
    assert "DesignPanel {" in menu
    assert "musicSettings: root.musicSettings" in menu
    assert "NiriConfigsPanel {" in menu
    assert "CompositorService.niri" in menu
    assert "setDesktopVisualizerMode" in design
    assert "setDesktopVisualizerSecondary" in design
    assert 'key: "lightning"' in design
    assert "LightningSpectrum {" in view
    assert "property bool lightning: root.style === \"lightning\"" in view
    assert "property int barCount: 48" in lightning

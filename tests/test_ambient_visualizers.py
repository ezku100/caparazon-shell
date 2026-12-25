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
VIEW = MUSIC / "visualizer" / "VisualizerView.qml"
VIZ_ITEM = MUSIC / "visualizer" / "VizItem.qml"
SETTINGS = MUSIC / "MusicSettings.qml"
CATALOG = MUSIC / "visualizer" / "lib" / "viz.js"
DESIGN_PANEL = (
    REPOSITORY_ROOT / "modules" / "secondmenu" / "DesignPanel.qml"
)

AMBIENT = {
    "swell": MUSIC / "SwellVisualizer.qml",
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
    view = contents(VIEW)
    item = contents(VIZ_ITEM)
    settings = contents(SETTINGS)
    catalog = contents(CATALOG)

    for component in (
        "SwellVisualizer",
        "LedVisualizer",
        "AuroraVisualizer",
        "EmbersVisualizer",
        "SparklesVisualizer",
    ):
        assert component in view

    for key in ("swell", "led", "aurora", "embers", "sparkles"):
        assert f'root.style === "{key}"' in view
        assert f'"{key}"' in catalog
        assert f'"{key}"' in settings or "Viz.isAmbient(value)" in settings

    # Los estilos ambientales no salen por el campo SpectrumField.
    assert "ambientStyle" in view
    assert "!root.ambientStyle" in view
    assert "ambientStage" in view
    # VizItem conserva la clave ambiental en vez de caer en bars.
    assert "Viz.isAmbient(item.rawStyle)" in item


def test_the_design_panel_offers_the_ambient_styles() -> None:
    panel = contents(DESIGN_PANEL)

    for key in ("swell", "led", "aurora", "embers", "sparkles"):
        assert f'key: "{key}"' in panel
    for icon in ("swell", "led", "aurora", "embers", "sparkles"):
        assert f'icon: "{icon}"' in panel
    # El estilo Rayos sigue disponible junto a los ambientales.
    assert 'key: "lightning"' in panel
    assert 'label: "Rayos"' in panel

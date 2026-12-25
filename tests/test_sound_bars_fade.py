"""Las barras de sonido se desvanecen tras un rato sin señal."""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
VIEW = REPOSITORY_ROOT / "modules" / "music" / "visualizer" / "VisualizerView.qml"
SPECTRUM = REPOSITORY_ROOT / "modules" / "music" / "Spectrum.qml"


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_desktop_visualizer_fades_out_after_silence() -> None:
    view = contents(VIEW)

    assert "readonly property int silenceTimeout: 4000" in view
    assert "property bool silenceHidden: false" in view
    assert "property real silenceFade: root.silenceHidden && !root.demo ? 0 : 1" in view
    assert "running: root.active && root.visible && !root.soundActive" in view
    assert "&& !root.demo && !root.silenceHidden" in view
    assert "onTriggered: root.silenceHidden = true" in view
    assert "onSoundActiveChanged: if (root.soundActive || root.demo)" in view
    assert "root.silenceHidden = false" in view
    assert "fade: motion.fade * root.silenceFade" in view
    assert "&& root.silenceFade > 0.002" in view
    assert "* auraMotion.fade\n            * root.silenceFade" in view
    assert "Behavior on silenceFade" in view
    assert "easing.type: Easing.OutQuart" in view


def test_compact_spectrum_fades_out_after_silence_while_playing() -> None:
    spectrum = contents(SPECTRUM)

    assert "readonly property int silenceTimeout: 4000" in spectrum
    assert "property bool silenceHidden: false" in spectrum
    assert "running: root.active && root.symmetric && root.playing" in spectrum
    assert "&& !root.hasActivity && !root.silenceHidden" in spectrum
    assert "onTriggered: root.silenceHidden = true" in spectrum
    assert "onHasActivityChanged: if (root.hasActivity)" in spectrum
    assert "onPlayingChanged: if (!root.playing)" in spectrum
    assert "opacity: root.playing && !root.silenceHidden ? 1 : 0" in spectrum
    # Marea conserva su onda incluso en silencio.
    assert "visible: root.mareaStyle" in spectrum

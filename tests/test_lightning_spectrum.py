"""Contrato del visualizador de audio estilo rayo.

LightningSpectrum dibuja barras como rayos con halo, ramificaciones y
partículas, siguiendo la maqueta de JavaScript con <canvas>.

Usa la misma fuente de datos que Spectrum (waves.json vía spectrumfeed.py).
"""

from __future__ import annotations

from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
LIGHTNING_SPECTRUM = REPOSITORY_ROOT / "modules" / "music" / "LightningSpectrum.qml"
SPECTRUM = REPOSITORY_ROOT / "modules" / "music" / "Spectrum.qml"
SPECTRUM_MATH = REPOSITORY_ROOT / "modules" / "music" / "SpectrumMath.js"


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_lightning_spectrum_exists() -> None:
    assert LIGHTNING_SPECTRUM.is_file()


def test_lightning_spectrum_imports_required_modules() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "import Quickshell" in spectrum
    assert "import Quickshell.Io" in spectrum
    assert "import QtQuick" in spectrum
    assert "import QtQuick.Shapes" in spectrum
    assert 'import "../../theme"' in spectrum
    assert 'import "SpectrumMath.js" as SpectrumMath' in spectrum


def test_lightning_spectrum_has_required_properties() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    # Propiedades principales
    assert "property bool active: false" in spectrum
    assert "property bool playing: false" in spectrum
    assert "property int barCount: 48" in spectrum
    assert "property real intensity: 0.7" in spectrum
    assert "property real maxHeightRatio: 0.72" in spectrum
    assert "property list<real> levels: []" in spectrum
    assert "implicitHeight: 64" in spectrum


def test_lightning_spectrum_shares_spectrum_feed() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    # Compatibilidad con Spectrum.qml
    assert "SpectrumFeed.acquire()" in spectrum
    assert "SpectrumFeed.release()" in spectrum
    assert "property bool holdingFeed: false" in spectrum
    assert "syncFeed()" in spectrum


def test_lightning_spectrum_reads_waves_json() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "FileView {" in spectrum
    assert 'path: Quickshell.env("HOME") + "/.cache/caparazon/waves.json"' in spectrum
    assert "wavesAdapter" in spectrum
    assert "property list<int> spec: []" in spectrum
    assert "JsonAdapter {" in spectrum


def test_lightning_spectrum_uses_spectrum_math_nextlevels() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "SpectrumMath.nextLevels(" in spectrum
    assert "SpectrumMath.ATTACK" in spectrum
    assert "SpectrumMath.RELEASE" in spectrum


def test_lightning_spectrum_has_bar_states_for_peaks() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "property var barStates: []" in spectrum
    assert "initBarStates()" in spectrum
    assert "countLiveParticles()" in spectrum
    assert "hashNoise(" in spectrum
    assert "state.h" in spectrum
    assert "state.pk" in spectrum
    assert "state.hold" in spectrum
    assert "state.particles" in spectrum


def test_lightning_spectrum_has_canvas() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "Canvas {" in spectrum
    assert "lightningCanvas" in spectrum
    assert "renderStrategy: Canvas.FramebufferObject" in spectrum
    assert 'getContext("2d")' in spectrum
    assert "hexToRgb(" in spectrum


def test_lightning_spectrum_draws_rayos() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    # Elementos visuales de los rayos
    assert "rayGrad" in spectrum
    assert "shadowBlur" in spectrum
    assert "globalCompositeOperation" in spectrum
    assert "'lighter'" in spectrum  # Canvas globalCompositeOperation value
    assert "drawPath(" in spectrum


def test_lightning_spectrum_has_particulas() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "state.particles.push" in spectrum
    assert "particles[j].age" in spectrum
    assert "particles[j].y" in spectrum
    assert "particles[j].x" in spectrum
    assert "particles[j].dx" in spectrum


def test_lightning_spectrum_has_circulitos_en_picos() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "ctx.arc(" in spectrum
    assert "ctx.fillStyle" in spectrum
    assert "ctx.strokeStyle" in spectrum
    assert "Math.max(0, Math.min(1," in spectrum  # Normalización de intensidad


def test_lightning_spectrum_uses_bass_smooth() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "bassSmooth" in spectrum
    assert "levels[i] || 0" in spectrum
    assert "Math.min(8, levels.length)" in spectrum


def test_lightning_spectrum_matches_compatible_api_with_spectrum() -> None:
    """LightningSpectrum debe ser intercambiable con Spectrum en API básica."""
    lightning = contents(LIGHTNING_SPECTRUM)
    original = contents(SPECTRUM)

    # Ambos deben tener estas propiedades básicas
    for prop in ["active", "playing", "levels", "hasActivity"]:
        assert f"property bool {prop}" in lightning or f"property list<real> {prop}" in lightning or "readonly property bool {prop}" in lightning or "readonly property list<real> {prop}" in lightning

    # Ambas deben usar SpectrumMath
    assert "SpectrumMath" in lightning
    assert "SpectrumMath" in original


def test_lightning_spectrum_bar_count_is_valid() -> None:
    """El número de barras debe ser 48 (entre 32 y 72)."""
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "property int barCount: 48" in spectrum
    # barCount debe estar en rango válido para rayos
    assert "barCount: 48" in spectrum
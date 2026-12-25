"""Contrato del visualizador de audio estilo rayo.

LightningSpectrum dibuja barras como rayos con halo, ramificaciones y
partículas, siguiendo la maqueta de JavaScript con <canvas> del apéndice A.

Según la especificación, el componente NO conoce la fuente de audio:
solo recibe `values` (lista 0..1), `active` y `playing` desde el exterior.
"""

from __future__ import annotations

from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
LIGHTNING_SPECTRUM = REPOSITORY_ROOT / "modules" / "music" / "LightningSpectrum.qml"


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


def test_lightning_spectrum_has_spec_properties() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    # Propiedades de la sección 3 de la especificación
    assert "property var values: []" in spectrum
    assert "property bool active: true" in spectrum
    assert "property bool playing: true" in spectrum
    assert "property int barCount: 48" in spectrum
    assert "property real intensity: 0.7" in spectrum
    assert "property color colorLow: Theme.m3Primary" in spectrum
    assert "property color colorMid: Theme.m3Primary" in spectrum
    assert "property color colorHigh: Theme.m3Primary" in spectrum
    assert "property real maxHeightRatio: 0.72" in spectrum


def test_lightning_spectrum_has_spec_constants() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    # Constantes de la sección 4 del apéndice A
    assert "readonly property real sidePad: 26" in spectrum
    assert "readonly property real baseY: height - 22" in spectrum
    assert "readonly property real maxBarHeight: height * maxHeightRatio" in spectrum


def test_lightning_spectrum_has_spec_algorithm() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    # Algoritmo de suavizado (4.1)
    assert "dt * 18" in spectrum  # ataque rápido
    assert "h - dt * 1.5" in spectrum  # caída lenta

    # Picos (4.2)
    assert "state.pk" in spectrum
    assert "state.hold" in spectrum
    assert "hold = 0.42" in spectrum
    assert "0.35" in spectrum  # 0.35 s entre circulitos
    assert "140" in spectrum  # máximo 140 partículas

    # Rayo (4.3)
    assert "hashNoise(" in spectrum
    assert "slice" in spectrum
    assert "Math.sin(Math.PI * f)" in spectrum
    assert "0.4 + 0.6" in spectrum
    assert "globalCompositeOperation = 'lighter'" in spectrum

    # Ramificaciones (4.4)
    assert "0.94 - 0.07 * inten" in spectrum

    # Circulito (4.5)
    assert "Math.min(1, (tgHeight / (pkHeight" in spectrum
    assert "2 + 3.2 * s" in spectrum

    # Marca del pico (4.6)
    assert "pkHeight > tgHeight + 0.04" in spectrum

    # Partículas (4.7)
    assert "life: 1.1 + Math.random() * 0.7" in spectrum
    assert "y -= 26 * dt" in spectrum

    # Resplandor (4.8)
    assert "bass" in spectrum
    assert "0.28 + root.bass * 0.5" in spectrum
    assert "0.35 + root.bass * 0.45" in spectrum


def test_lightning_spectrum_has_canvas() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "Canvas {" in spectrum
    assert "lightningCanvas" in spectrum
    assert "renderStrategy: Canvas.Threaded" in spectrum
    assert "renderTarget: Canvas.FramebufferObject" in spectrum
    assert 'getContext("2d")' in spectrum


def test_lightning_spectrum_has_color_functions() -> None:
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "rgbToDec(" in spectrum
    assert "deriveLow(" in spectrum


def test_lightning_spectrum_does_not_read_waves_json() -> None:
    """El componente no debe conocer la fuente de audio (sección 5)."""
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "FileView" not in spectrum
    assert "waves.json" not in spectrum
    assert "SpectrumFeed" not in spectrum


def test_lightning_spectrum_receives_values_from_outside() -> None:
    """Recibe `values` desde el exterior, no lee el sampler directamente."""
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "property var values: []" in spectrum


def test_lightning_spectrum_stops_repaint_on_pause() -> None:
    """Con playing: false y sin actividad, CPU a cero (sección 5)."""
    spectrum = contents(LIGHTNING_SPECTRUM)

    assert "needsRepaint" in spectrum
    assert "requestPaint" in spectrum
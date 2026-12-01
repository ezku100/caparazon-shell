"""Contrato de la lógica del espectro del modo compacto de Música.

El mapeo de bytes a niveles, el suavizado y el degradado viven en
``modules/music/SpectrumMath.js``; aquí se ejecuta con node y se comprueba
también el cableado del panel.
"""

from __future__ import annotations

import shutil
import subprocess
from dataclasses import dataclass
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
HARNESS = REPOSITORY_ROOT / "tests" / "support" / "spectrum_math_harness.js"
SPECTRUM_MATH = REPOSITORY_ROOT / "modules" / "music" / "SpectrumMath.js"


SPECTRUM = REPOSITORY_ROOT / "modules" / "music" / "Spectrum.qml"


@dataclass(frozen=True, slots=True)
class SpectrumCase:
    """Resultado de un escenario del espectro."""

    ok: bool
    detail: str


def run_cases() -> dict[str, SpectrumCase]:
    """Ejecuta los escenarios del espectro y devuelve sus resultados."""
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    runner = node or "node"
    result = subprocess.run(  # noqa: S603
        [runner, str(HARNESS)],
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    assert result.returncode == 0, result.stderr

    cases: dict[str, SpectrumCase] = {}
    for line in result.stdout.splitlines():
        parts = line.split("\t")
        if len(parts) != 3:
            continue
        case_id, verdict, detail = parts
        cases[case_id] = SpectrumCase(ok=verdict == "PASS", detail=detail)
    return cases


CASES = run_cases()


def contents(path: Path) -> str:
    """Devuelve el contenido de un archivo del repositorio."""
    return path.read_text(encoding="utf-8")


@pytest.mark.parametrize("case_id", sorted(CASES))
def test_the_spectrum_math_contract(case_id: str) -> None:
    """Cada escenario del espectro debe cumplirse."""
    case = CASES[case_id]

    assert case.ok, case.detail


def test_the_spectrum_math_module_exists() -> None:
    """La lógica del espectro vive en un módulo propio."""
    assert SPECTRUM_MATH.is_file()


def test_the_spectrum_can_draw_waves_instead_of_bars() -> None:
    """El modo onda dibuja una curva suave y esconde las barras."""
    spectrum = SPECTRUM.read_text(encoding="utf-8")

    assert "property bool waveStyle: false" in spectrum
    assert "readonly property list<point> waveStroke" in spectrum
    assert "PathPolyline" in spectrum
    # Las barras se esconden en el modo onda.
    assert "visible: !root.waveStyle" in spectrum
    # La onda va a todo el ancho y se oculta si no hay actividad.
    assert "anchors.leftMargin: 14" not in spectrum
    assert "root.waveStyle && root.hasActivity" in spectrum
    assert "readonly property bool hasActivity" in spectrum
    # El relleno cuelga debajo del trazo y no lleva borde.
    assert "readonly property list<point> waveStroke" in spectrum
    assert "readonly property list<point> waveFill" in spectrum
    assert "path: root.waveStroke" in spectrum
    assert "path: root.waveFill" in spectrum
    # Una sola ShapePath con relleno y trazo: el relleno sigue la misma
    # curva que la onda y no se sale de ella.
    assert "id: waveFillShape" not in spectrum
    assert "preferredRendererType: Shape.CurveRenderer" in spectrum
    assert "path: root.waveFill" in spectrum
    # El color de énfasis del tema, con el relleno casi transparente: el
    # acento del tema es un lila pálido y con más alfa parecía un fondo
    # blanco.
    assert "Qt.alpha(Theme.m3Primary, 0.05)" in spectrum
    assert "strokeColor: Theme.m3Primary" in spectrum
    # La curva se interpola para que salga redondeada.
    assert "const steps = (count - 1) * 2" in spectrum

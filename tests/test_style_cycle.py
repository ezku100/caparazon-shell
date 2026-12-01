"""Contrato del ciclo rápido de estilos de color.

El paso de un estilo al siguiente vive en
``modules/secondmenu/StyleCycle.js``; aquí se ejecuta con node y se
comprueba también el cableado del panel de Configs rápidas.
"""

from __future__ import annotations

import shutil
import subprocess
from dataclasses import dataclass
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
HARNESS = REPOSITORY_ROOT / "tests" / "support" / "style_cycle_harness.js"
STYLE_CYCLE = REPOSITORY_ROOT / "modules" / "secondmenu" / "StyleCycle.js"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "QuickSettingsPanel.qml"


@dataclass(frozen=True, slots=True)
class StyleCase:
    """Resultado de un escenario del ciclo de estilos."""

    ok: bool
    detail: str


def run_cases() -> dict[str, StyleCase]:
    """Ejecuta los escenarios del ciclo y devuelve sus resultados."""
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

    cases: dict[str, StyleCase] = {}
    for line in result.stdout.splitlines():
        if not line.strip():
            continue
        case_id, verdict, detail = line.split("\t", 2)
        cases[case_id] = StyleCase(ok=verdict == "PASS", detail=detail)
    return cases


CASES = run_cases()


def test_the_style_cycle_has_scenarios() -> None:
    """El módulo tiene que tener casos que comprobar."""
    assert CASES, "el harness no devolvió ningún escenario"


@pytest.mark.parametrize("case_id", sorted(CASES))
def test_the_style_cycle_contract(case_id: str) -> None:
    """Cada escenario del ciclo de estilos debe cumplirse."""
    case = CASES[case_id]

    assert case.ok, case.detail


def test_the_style_cycle_module_exists() -> None:
    """La lógica del ciclo vive en un módulo propio."""
    assert STYLE_CYCLE.is_file()


def test_the_quick_settings_cycles_the_style() -> None:
    """En Configs rápidas hay un tile que pasa de estilo con un toque."""
    contents = PANEL.read_text(encoding="utf-8")

    assert 'import "./StyleCycle.js" as StyleCycle' in contents
    assert "StyleCycle.next(" in contents
    assert "ThemeStyle.setStyle(" in contents
    # Al tocarlo a mano se apaga el modo día/noche, que si no lo devuelve.
    assert "ThemeStyle.setAutoStyle(false)" in contents

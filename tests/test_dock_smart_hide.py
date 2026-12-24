"""Contrato de los estados del dock inteligente.

El dock se aparta cuando una ventana ocupa la pantalla, vuelve al borde al
acercar el ratón y se retira otra vez al dejarlo. Toda esa lógica vive en
``modules/dock/DockSmartHide.js`` como funciones puras, así que se puede
ejecutar con node y comprobar sin levantar la shell.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path
from typing import TypedDict, cast

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
HARNESS = REPOSITORY_ROOT / "tests" / "support" / "dock_smart_hide_harness.js"
SMART_HIDE = REPOSITORY_ROOT / "modules" / "dock" / "DockSmartHide.js"


class StateCase(TypedDict):
    """Resultado de un escenario de estado del dock."""

    ok: bool
    expected: object
    value: object
    detail: str


def run_cases() -> dict[str, StateCase]:
    """Ejecuta los escenarios del dock y devuelve sus resultados."""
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
    payload = cast("dict[str, object]", json.loads(result.stdout))
    return cast("dict[str, StateCase]", payload)


CASES = run_cases()


@pytest.mark.parametrize("case_id", sorted(CASES))
def test_the_dock_follows_its_smart_hide_states(case_id: str) -> None:
    """Cada escenario del dock debe cumplirse."""
    case = CASES[case_id]

    assert case["ok"], (
        f"{case_id}: se esperaba {case['expected']!r} y se obtuvo {case['value']!r}"
        f" ({case['detail']})"
    )

def test_the_dock_keeps_a_hot_edge_at_the_bottom() -> None:
    """Apartado, el dock deja una franja con la que se puede volver a llamar."""
    case = CASES["mascara-oculta"]

    assert case["value"] == {"x": 780, "y": 58, "width": 360, "height": 6}


def test_the_window_metrics_keep_the_hot_edge_at_the_screen_border() -> None:
    """Con la ventana real (grosor 52+12+10) la máscara oculta queda en el filo.

    Además, la reserva del dock anclado suma el hueco del flotante y la
    proximidad usa el grosor más ese hueco para cubrir el cuerpo separado.
    """
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    script = f"""
const fs = require("node:fs");
const vm = require("node:vm");
const context = vm.createContext({{}});
vm.runInContext(fs.readFileSync({json.dumps(str(SMART_HIDE))}, "utf8"), context, {{
    filename: "DockSmartHide.js"
}});
const D = context;
const bottom = {{
    surfaceWidth: 1920, surfaceHeight: 74,
    dockLength: 572, dockThickness: 52, shadowPad: 12,
    hotEdge: 16, bottomGap: 6, position: "bottom"
}};
const right = {{
    surfaceWidth: 74, surfaceHeight: 1080,
    dockLength: 572, dockThickness: 52, shadowPad: 12,
    hotEdge: 16, bottomGap: 6, position: "right"
}};
const proximity = {{
    screenWidth: 1920, screenHeight: 1080,
    dockLength: 572, dockThickness: 58, shadowPad: 12,
    position: "bottom"
}};
console.log(JSON.stringify({{
    hiddenBottom: D.maskRect("hidden", bottom),
    revealedBottom: D.maskRect("revealed", bottom),
    hiddenRight: D.maskRect("hidden", right),
    revealedRight: D.maskRect("revealed", right),
    anchoredFloating: D.exclusiveZone(true, bottom),
    body: D.bodyRect(proximity)
}}));
"""
    result = subprocess.run(
        [node, "-e", script], capture_output=True, text=True, timeout=30, check=False
    )
    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout)

    assert payload["hiddenBottom"] == {
        "x": 674, "y": 58, "width": 572, "height": 16
    }
    assert payload["revealedBottom"] == {
        "x": 674, "y": 12, "width": 572, "height": 52
    }
    assert payload["hiddenRight"] == {
        "x": 58, "y": 254, "width": 16, "height": 572
    }
    assert payload["revealedRight"] == {
        "x": 22, "y": 254, "width": 52, "height": 572
    }
    assert payload["anchoredFloating"] == 58
    # La reserva de proximidad cubre desde el borde superior real del cuerpo
    # flotante (1080 - 6 - 52) hasta el filo inferior.
    assert payload["body"] == {
        "x": 674, "y": 1022, "width": 572, "height": 58
    }

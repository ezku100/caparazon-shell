"""El reloj queda centrado en la barra aunque comparta el carril central.

`centerLaneX()` centraba el grupo completo del carril central. En cuanto
había otro módulo en ese carril (actualizaciones o música), el reloj se
desplazaba a un lado. La posición del reloj manda: su caja se centra en la
barra y los demás módulos del carril se reparten a izquierda y derecha.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
BAR_CONFIG = REPOSITORY_ROOT / "modules" / "bar" / "BarConfig.js"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"


def _node(script: str) -> dict[str, object]:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    result = subprocess.run(  # noqa: S603
        [node, "-e", script],
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def test_center_lane_x_centers_the_clock_box() -> None:
    payload = _node(
        f"""
const C = require({json.dumps(str(BAR_CONFIG))});
const barWidth = 1600;
const cases = {{
    alone: C.centerLaneX(barWidth, 180, 0, 180, true),
    with_left_sibling: C.centerLaneX(barWidth, 420, 128, 180, true),
    with_right_sibling: C.centerLaneX(barWidth, 360, 0, 180, true),
    centered_only: C.centerLaneX(barWidth, 180, 0, 180, false),
    rounded: C.centerLaneX(1001, 200, 30, 141, true),
    invalid: C.centerLaneX(NaN, NaN, NaN, NaN, true)
}};
console.log(JSON.stringify(cases));
"""
    )
    # Solo el reloj: x = centro - mitad.
    assert payload["alone"] == 710
    # Con un módulo de 120 px y 8 px de separación a su izquierda:
    # x = 800 - 128 - 90 = 582. El centro del reloj cae en 800 - 90 = 710,
    # que es justo la mitad de 1600.
    assert payload["with_left_sibling"] == 582
    # Con un módulo a la derecha el reloj no se mueve.
    assert payload["with_right_sibling"] == 710
    # Sin reloj se centra el grupo completo.
    assert payload["centered_only"] == 710
    # Redondeo entero del centro exacto (1001/2 - 30 - 70.5 = 400).
    assert payload["rounded"] == 400
    # Casos inválidos no producen NaN.
    assert payload["invalid"] == 0


def test_the_clock_stays_centered_when_the_bar_is_resized() -> None:
    """Al cambiar el ancho de la barra (slider) el centro del reloj no se mueve."""
    payload = _node(
        f"""
const C = require({json.dumps(str(BAR_CONFIG))});
const widths = [1400, 1280, 1100, 1056, 960, 800];
const hasLeftSibling = true;
const result = widths.map((barWidth) => {{
    const clusterWidth = 420;
    const clockOffset = 128;
    const clockWidth = 180;
    const x = C.centerLaneX(barWidth, clusterWidth, clockOffset,
        clockWidth, hasLeftSibling);
    const clockCenter = x + clockOffset + clockWidth / 2;
    return {{
        barWidth,
        x,
        clockCenter,
        barCenter: barWidth / 2,
        delta: clockCenter - barWidth / 2
    }};
}});
console.log(JSON.stringify(result));
"""
    )
    assert isinstance(payload, list)
    for item in payload:
        # El redondeo a entero deja como mucho medio píxel de diferencia.
        assert abs(item["delta"]) <= 0.5000001, item


def test_the_bar_uses_the_clock_box_not_only_the_cluster_width() -> None:
    contents = BAR.read_text(encoding="utf-8")

    assert "function centerClockSlot()" in contents
    assert "BarConfig.centerLaneX(" in contents
    assert "clockSlot.x" in contents
    assert "clockSlot.width" in contents
    assert "x: Math.round(horizontalBar.centerLaneX())" in contents
    # Sigue usando el reloj del carril central y no otro módulo homónimo.
    assert 'slot.lane !== "center"' in contents
    assert 'slot.moduleId !== "clock"' in contents
    assert 'model.indexOf("clock") >= 0' in contents

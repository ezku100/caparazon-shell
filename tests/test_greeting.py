"""Contrato del saludo en japonés de la tarjeta del usuario.

La lógica vive en ``modules/secondmenu/Greeting.js`` y QML la carga como
JavaScript. Aquí se ejecuta con node, como se hace con el calendario y los
iconos, para comprobar que la hora decide entre mañana, tarde y noche.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path
from typing import cast

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
HARNESS = REPOSITORY_ROOT / "tests" / "support" / "greeting_harness.js"


def run_scenarios() -> None:
    """Ejecuta los escenarios; fallan si alguno no cuadra."""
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
    assert payload["failed"] == 0, result.stderr


def test_the_greeting_depends_on_the_hour() -> None:
    """Mañana, tarde y noche tienen su propio saludo."""
    run_scenarios()

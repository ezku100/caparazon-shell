"""Contrato de las ayudas de Bluetooth: icono del dispositivo y bateria.

El modulo vive en ``modules/secondmenu/BluetoothDevice.js`` y QML lo carga
como JavaScript. Aqui se ejecuta con node, como se hace con los iconos de la
barra, para comprobar como traduce el nombre que da BlueZ al nombre del tema
y cuando aparece el nivel de bateria.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path
from typing import cast

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
HARNESS = REPOSITORY_ROOT / "tests" / "support" / "bluetooth_device_harness.js"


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


def test_the_bluetooth_helper_translates_icons_and_battery() -> None:
    """El icono de BlueZ se busca tambien con el nombre del tema."""
    run_scenarios()

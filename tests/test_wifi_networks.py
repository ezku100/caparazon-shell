"""Contrato de los datos de una red WiFi en el menú de redes.

El nombre y la señal de cada red salen de
``modules/secondmenu/WifiNetworks.js``; aquí se ejecuta con node y se
comprueba también el menú que las muestra.
"""

from __future__ import annotations

import shutil
import subprocess
from dataclasses import dataclass
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
HARNESS = REPOSITORY_ROOT / "tests" / "support" / "wifi_networks_harness.js"
WIFI_NETWORKS = REPOSITORY_ROOT / "modules" / "secondmenu" / "WifiNetworks.js"
MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "WifiNetworkMenu.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "QuickSettingsPanel.qml"


@dataclass(frozen=True, slots=True)
class NetworkCase:
    """Resultado de un escenario de los datos de una red."""

    ok: bool
    detail: str


def run_cases() -> dict[str, NetworkCase]:
    """Ejecuta los escenarios de las redes y devuelve sus resultados."""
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

    cases: dict[str, NetworkCase] = {}
    for line in result.stdout.splitlines():
        if not line.strip():
            continue
        case_id, verdict, detail = line.split("\t", 2)
        cases[case_id] = NetworkCase(ok=verdict == "PASS", detail=detail)
    return cases


CASES = run_cases()


def test_the_networks_have_scenarios() -> None:
    """El módulo tiene que tener casos que comprobar."""
    assert CASES, "el harness no devolvió ningún escenario"


@pytest.mark.parametrize("case_id", sorted(CASES))
def test_the_networks_contract(case_id: str) -> None:
    """Cada escenario de los datos de una red debe cumplirse."""
    case = CASES[case_id]

    assert case.ok, case.detail


def test_the_networks_module_exists() -> None:
    """Los datos de una red viven en un módulo propio."""
    assert WIFI_NETWORKS.is_file()


def test_the_wifi_menu_lists_the_networks() -> None:
    """El menú de redes muestra cada red con su señal."""
    contents = MENU.read_text(encoding="utf-8")

    # IconImage vive en Quickshell.Widgets: sin el import el panel no carga.
    assert "import Quickshell.Widgets" in contents
    assert 'import "./WifiNetworks.js" as WifiNetworks' in contents
    assert "WifiNetworks.label(" in contents
    assert "WifiNetworks.signalIcon(" in contents


def test_the_panel_names_the_connected_network() -> None:
    """El subtítulo del tile sale del módulo: una red oculta se nombra."""
    contents = PANEL.read_text(encoding="utf-8")

    assert 'import "./WifiNetworks.js" as WifiNetworks' in contents
    assert "WifiNetworks.connectedName(" in contents


def test_the_panel_connects_and_disconnects_the_networks() -> None:
    """En Configs rápidas se puede conectar y desconectar una red."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "function toggleNetwork(" in contents
    assert ".connect()" in contents
    assert ".disconnect()" in contents
    assert "WifiNetworkMenu {" in contents

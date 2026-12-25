"""El motor de fondos necesita el módulo QML QtMultimedia instalado."""

from __future__ import annotations

import json
import subprocess
from pathlib import Path

from tests.support.backend import backend_binary

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
DEPS_BIN = backend_binary("caparazon-deps")


def test_qtmultimedia_is_a_declared_required_dependency() -> None:
    result = subprocess.run(
        [str(DEPS_BIN), "json"],
        capture_output=True,
        text=True,
        timeout=30,
        check=True,
    )
    payload = json.loads(result.stdout)
    assert "qml6-module-qtmultimedia" in payload["required"]
    assert "qml6-module-qtmultimedia" in payload["package_map"]
    package_map = payload["package_map"]["qml6-module-qtmultimedia"]
    assert package_map["debian"] == "qml6-module-qtmultimedia"
    assert package_map["arch"] == "qt6-multimedia"
    assert package_map["fedora"] == "qt6-qtmultimedia"

    installer = (REPOSITORY_ROOT / "packaging" / "install-deps.sh").read_text(
        encoding="utf-8"
    )
    assert "qml6-module-qtmultimedia" in installer
    assert "_qml_top_ok Multimedia" in installer
    for package in package_map.values():
        if package is not None:
            assert package in installer

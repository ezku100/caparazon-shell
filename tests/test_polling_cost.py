"""Las consultas periódicas no arrancan Python cuando no hace falta.

`caparazon-wm` cuesta entre 0,05 y 0,7 s de CPU por llamada: repetido cada
pocos segundos y por monitor, la shell en reposo gastaba un cuarto de núcleo.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
MONITOR = ROOT / "modules" / "bar" / "resource-monitor.sh"
CLOCK = ROOT / "modules" / "bar" / "Clock.qml"


def stub(directory: Path, name: str, body: str) -> Path:
    """Un ejecutable falso que además deja constancia de que se llamó."""
    directory.mkdir(exist_ok=True)
    called = directory / f"{name}.called"
    path = directory / name
    path.write_text(f'#!/bin/bash\ntouch "{called}"\n{body}\n', encoding="utf-8")
    path.chmod(0o755)
    return called


def first_profile(tools: Path) -> str:
    """El perfil de energía de la primera línea del monitor de recursos."""
    bash = shutil.which("bash")
    if bash is None:
        pytest.skip("bash no disponible")
    environ = os.environ | {"PATH": f"{tools}:{os.environ['PATH']}"}
    with subprocess.Popen(  # noqa: S603
        [bash, str(MONITOR)], stdout=subprocess.PIPE, text=True, env=environ
    ) as process:
        assert process.stdout is not None
        line = process.stdout.readline()
        process.kill()
    return line.split()[5]


def test_the_power_profile_comes_straight_from_dbus(tmp_path: Path) -> None:
    tools = tmp_path / "bin"
    stub(tools, "busctl", "echo 's \"power-saver\"'")
    python_cli = stub(tools, "caparazon-wm", "echo '{\"profile\": \"balanced\"}'")

    assert first_profile(tools) == "power-saver"
    assert not python_cli.exists()


def test_without_power_profiles_daemon_the_cli_still_answers(tmp_path: Path) -> None:
    tools = tmp_path / "bin"
    stub(tools, "busctl", "exit 1")
    python_cli = stub(tools, "caparazon-wm", "echo '{\"profile\": \"performance\"}'")

    assert first_profile(tools) == "performance"
    assert python_cli.exists()


def record_status(tmp_path: Path, tools: Path) -> dict[str, object]:
    """Ejecuta el comando que el reloj repite cada dos segundos."""
    match = re.search(
        r"id: recordStatus\s+command: (\[.*?\])\n", CLOCK.read_text("utf-8"), re.DOTALL
    )
    assert match is not None
    result = subprocess.run(  # noqa: S603
        json.loads(match.group(1)),
        capture_output=True,
        text=True,
        check=True,
        env={
            "PATH": f"{tools}:{os.environ['PATH']}",
            "HOME": str(tmp_path),
            "XDG_CACHE_HOME": str(tmp_path / "cache"),
        },
    )
    return json.loads(result.stdout)


def test_the_clock_skips_the_cli_when_nothing_is_recording(tmp_path: Path) -> None:
    tools = tmp_path / "bin"
    python_cli = stub(tools, "caparazon-wm", "echo '{\"recording\": true}'")

    assert record_status(tmp_path, tools) == {"recording": False}
    assert not python_cli.exists()


def test_the_clock_asks_the_cli_during_a_recording(tmp_path: Path) -> None:
    tools = tmp_path / "bin"
    python_cli = stub(tools, "caparazon-wm", "echo '{\"recording\": true}'")
    state = tmp_path / "cache" / "caparazon" / "record.json"
    state.parent.mkdir(parents=True)
    state.write_text("{}", encoding="utf-8")

    assert record_status(tmp_path, tools) == {"recording": True}
    assert python_cli.exists()

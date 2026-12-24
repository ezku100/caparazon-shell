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


def test_reading_the_profile_calls_powerprofilesctl_once(tmp_path: Path) -> None:
    """`powerprofilesctl` es Python: cada llamada cuesta 0,12 s de CPU."""
    tools = tmp_path / "bin"
    calls = tmp_path / "calls"
    stub(
        tools,
        "powerprofilesctl",
        f'echo "$1" >> "{calls}"\n'
        "[ \"$1\" = list ] && printf '%s\\n' '  power-saver:' '* balanced:'\n"
        "[ \"$1\" = get ] && echo balanced\nexit 0",
    )
    result = subprocess.run(  # noqa: S603
        ["python3", str(ROOT / "integration/bin/caparazon-wm.py"), "power-profile"],  # noqa: S607
        capture_output=True,
        text=True,
        check=True,
        env=os.environ
        | {"PATH": f"{tools}:{os.environ['PATH']}", "NIRI_SOCKET": "/tmp/niri.sock"},
    )

    assert json.loads(result.stdout) == {
        "profile": "balanced",
        "choices": ["power-saver", "balanced"],
        "backend": "ppd",
    }
    assert calls.read_text(encoding="utf-8").split() == ["list"]


def test_the_open_panel_polls_the_profile_calmly() -> None:
    contents = (ROOT / "modules/secondmenu/QuickSettingsPanel.qml").read_text("utf-8")
    match = re.search(r"id: profileRefresh\s+interval: (\d+)", contents)

    assert match is not None
    assert int(match.group(1)) >= 2000


def test_a_running_query_does_not_undo_the_click() -> None:
    """Traía el perfil anterior y el botón retrocedía hasta la siguiente."""
    contents = (ROOT / "modules/secondmenu/QuickSettingsPanel.qml").read_text("utf-8")
    body = contents[contents.index("function cyclePowerProfile() {") :]
    body = body[: body.index("\n    }\n")]

    assert body.index("profileQuery.running = false") < body.index(
        "root.powerProfile = next"
    )


def test_the_bar_chip_reads_the_profile_once_it_is_set() -> None:
    """Leer es más rápido que cambiar: a los 250 ms volvía el perfil viejo."""
    contents = (ROOT / "modules/bar/PowerProfile.qml").read_text("utf-8")
    body = contents[contents.index("function applyProfile(next) {") :]
    body = body[: body.index("\n    }\n")]
    setter = contents[contents.index("id: setter") :]

    assert "refresh.restart()" not in body
    assert "setter.running = true" in body
    assert "refresh.restart()" in setter[: setter.index("\n    }\n")]

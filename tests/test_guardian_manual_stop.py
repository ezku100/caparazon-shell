"""El guardián relanza una shell caída, no una que se detuvo a propósito."""

from __future__ import annotations

import os
import shutil
import subprocess
from pathlib import Path

import pytest

GUARDIAN = (
    Path(__file__).resolve().parents[1] / "integration/bin/caparazon-guardian.sh"
)


def restarts_when(tmp_path: Path, state: str) -> bool:
    """Ejecuta el guardián sin esperas y mira si pidió reiniciar el servicio."""
    bash = shutil.which("bash")
    if bash is None:
        pytest.skip("bash no disponible")
    tools = tmp_path / "bin"
    tools.mkdir()
    log = tmp_path / "systemctl.log"
    stubs = {
        "systemctl": f'echo "$*" >> "{log}"\n'
        f'case "$2" in is-active) echo {state}; exit 3 ;; is-failed) '
        f"echo {state}; [ {state} = failed ] ;; esac",
        "pgrep": "exit 1",
        "caparazon-shell-path": f'echo "{tmp_path}"',
        # 40 vueltas instantáneas equivalen a 80 s reales; después se corta.
        # `kill 0` sólo alcanza al grupo de la prueba, nunca a la sesión.
        "sleep": f'echo x >> "{tmp_path}/n"\n'
        f'[ "$(wc -l < "{tmp_path}/n")" -lt 40 ] || kill 0',
    }
    for name, body in stubs.items():
        path = tools / name
        path.write_text(f"#!{bash}\n{body}\n", encoding="utf-8")
        path.chmod(0o755)
    script = tmp_path / "caparazon-guardian.sh"
    shutil.copy(GUARDIAN, script)
    subprocess.run(  # noqa: S603
        [bash, str(script)],
        env=os.environ | {"PATH": f"{tools}:{os.environ['PATH']}"},
        capture_output=True,
        timeout=20,
        check=False,
        start_new_session=True,
    )
    return "--user restart" in log.read_text(encoding="utf-8")


def test_a_failed_shell_is_started_again(tmp_path: Path) -> None:
    assert restarts_when(tmp_path, "failed")


def test_a_shell_stopped_by_the_user_stays_stopped(tmp_path: Path) -> None:
    assert not restarts_when(tmp_path, "inactive")

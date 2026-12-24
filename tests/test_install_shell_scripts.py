"""Todo script que la shell ejecuta por ruta relativa llega a la instalación."""

from __future__ import annotations

import os
import re
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
INSTALLER = REPOSITORY_ROOT / "install.sh"
RESOLVED = re.compile(r'Qt\.resolvedUrl\("(scripts/[^"]+)"\)')


def test_the_scripts_used_by_the_shell_are_installed(tmp_path: Path) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    used = RESOLVED.findall((REPOSITORY_ROOT / "shell.qml").read_text(encoding="utf-8"))
    assert used, "shell.qml ya no usa scripts por ruta relativa"
    home = tmp_path / "home"
    home.mkdir()

    result = subprocess.run(  # noqa: S603
        [str(INSTALLER), "instalar"],
        input="n\n",
        capture_output=True,
        text=True,
        env={
            "HOME": str(home),
            "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
            "XDG_CONFIG_HOME": str(home / ".config"),
            "XDG_DATA_HOME": str(home / ".local" / "share"),
            "XDG_CACHE_HOME": str(home / ".cache"),
            "XDG_RUNTIME_DIR": str(tmp_path / "runtime"),
            "XDG_CURRENT_DESKTOP": "niri",
            "GIT_TERMINAL_PROMPT": "0",
        },
        timeout=300,
        check=False,
    )

    assert result.returncode == 0, result.stderr
    installed = home / ".config" / "quickshell" / "caparazon"
    for script in used:
        assert os.access(installed / script, os.X_OK), script

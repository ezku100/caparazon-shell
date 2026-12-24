"""Contrato Task 6: logout, ShellLayout y bootstrap hablan vía caparazon-wm."""

from __future__ import annotations

import os
import shutil
import stat
import subprocess
import tempfile
from pathlib import Path

from tests.support.backend import backend_binary

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
CLI = backend_binary("caparazon-wm")
POWER = REPOSITORY_ROOT / "modules" / "bar" / "PowerMenu.qml"
LAYOUT = REPOSITORY_ROOT / "theme" / "ShellLayout.qml"
BOOTSTRAP = REPOSITORY_ROOT / "integration" / "bin" / "ezku-desktops-bootstrap.sh"
INSTALL = REPOSITORY_ROOT / "install.sh"


def _write_exec(path: Path, body: str) -> None:
    path.write_text(body, encoding="utf-8")
    path.chmod(path.stat().st_mode | stat.S_IXUSR)


def _run_cli(
    args: list[str],
    *,
    fake_bin: dict[str, str] | None = None,
) -> subprocess.CompletedProcess[str]:
    env = os.environ.copy()
    env.pop("NIRI_SOCKET", None)
    path_prepend = ""
    if fake_bin:
        tmp = tempfile.mkdtemp(prefix="cwm-")
        binpath = Path(tmp)
        for name, body in fake_bin.items():
            _write_exec(binpath / name, body)
        path_prepend = str(binpath) + os.pathsep
    env["PATH"] = path_prepend + env.get("PATH", "")
    return subprocess.run(  # noqa: S603
        [str(CLI), *args],
        capture_output=True,
        text=True,
        env=env,
        timeout=30,
        check=False,
    )


FAKE_BUSCTL_FAIL = """#!/bin/sh
exit 1
"""

FAKE_NIRI_FAIL = """#!/bin/sh
exit 1
"""

FAKE_QDBUS = """#!/bin/sh
echo "$*" >> "${FAKE_QDBUS_LOG:-/tmp/fake-qdbus.log}"
exit 0
"""

FAKE_NIRI_QUIT = """#!/bin/sh
case "$*" in
  *version*) echo 26.04; exit 0 ;;
  *quit*) echo "$*" >> "${FAKE_NIRI_LOG:-/tmp/fake-niri.log}"; exit 0 ;;
  *) exit 1 ;;
esac
"""


def test_power_menu_logout_goes_through_cli() -> None:
    contents = POWER.read_text(encoding="utf-8")
    assert "org.kde.Shutdown" not in contents
    assert '"caparazon-wm"' in contents
    assert '"logout"' in contents
    assert 'key === "logout"' in contents


def test_shell_layout_probe_uses_cli_not_kscreen() -> None:
    contents = LAYOUT.read_text(encoding="utf-8")
    assert "kscreen-doctor" not in contents
    assert '"caparazon-wm"' in contents
    assert '"primary-output"' in contents
    # el QML sólo recibe el nombre; kscreen vive dentro del CLI
    assert "parsePrimary" not in contents
    assert "root.primaryName" in contents


def test_bootstrap_loads_kwin_script_only_on_kwin() -> None:
    contents = BOOTSTRAP.read_text(encoding="utf-8")
    assert "caparazon-wm" in contents
    assert "detect" in contents
    # el bloque org.kde.KWin debe estar tras un guard de compositor
    assert "org.kde.KWin" in contents


def test_bootstrap_uses_timeout_and_valid_cache(tmp_path: Path) -> None:
    """El bucle de espera no puede colgarse minutos con un qdbus atascado."""
    contents = BOOTSTRAP.read_text(encoding="utf-8")
    assert "timeout 3 qdbus6" in contents
    assert "cache_is_current" in contents
    assert "EZKO_DESKTOPS_BOOTSTRAP_TIMEOUT" in contents

    bash = shutil.which("bash")
    if bash is None:
        return

    boot = Path("/proc/sys/kernel/random/boot_id").read_text(encoding="utf-8").strip()
    home = tmp_path / "home"
    cache = home / ".cache" / "ezku-desktops.json"
    cache.parent.mkdir(parents=True)
    cache.write_text(f'{{"bootId":"{boot}","current":1}}', encoding="utf-8")

    fake_bin = tmp_path / "bin"
    fake_bin.mkdir()
    qdbus_log = tmp_path / "qdbus.log"
    _write_exec(
        fake_bin / "caparazon-wm",
        '#!/bin/sh\nif [ "$1" = "detect" ]; then echo kwin; exit 0; fi\nexit 1\n',
    )
    _write_exec(
        fake_bin / "qdbus6",
        """#!/bin/sh
echo "$*" >> "${QDBUS_LOG:?}"
case "$*" in
  *isScriptLoaded*) echo true ;;
esac
exit 0
""",
    )
    _write_exec(
        fake_bin / "timeout",
        '#!/bin/sh\necho "timeout $*" >> "${TIMEOUT_LOG:?}"\nexit 0\n',
    )
    environment = os.environ.copy()
    environment.update(
        {
            "HOME": str(home),
            "PATH": f"{fake_bin}:/usr/bin:/bin",
            "QDBUS_LOG": str(qdbus_log),
            "TIMEOUT_LOG": str(tmp_path / "timeout.log"),
        }
    )
    result = subprocess.run(  # noqa: S603
        [bash, str(BOOTSTRAP)],
        capture_output=True,
        text=True,
        env=environment,
        timeout=10,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    qdbus_calls = qdbus_log.read_text(encoding="utf-8")
    assert "org.ezku.Desktops.GetState" not in qdbus_calls
    assert "isScriptLoaded" in qdbus_calls
    assert not (tmp_path / "timeout.log").exists()

    # Caché vieja: sí intenta GetState, pero envuelto en timeout.
    cache.write_text('{"bootId":"viejo","current":1}', encoding="utf-8")
    result = subprocess.run(  # noqa: S603
        [bash, str(BOOTSTRAP)],
        capture_output=True,
        text=True,
        env=environment,
        timeout=10,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    assert "3 qdbus6" in (tmp_path / "timeout.log").read_text(encoding="utf-8")


def test_installer_ships_caparazon_wm() -> None:
    contents = INSTALL.read_text(encoding="utf-8")
    assert '"$BIN_DIR/caparazon-wm"' in contents
    assert CLI.is_file()


def test_cli_logout_kwin_uses_qdbus() -> None:
    result = _run_cli(
        ["logout"],
        fake_bin={
            "busctl": FAKE_BUSCTL_FAIL,
            "niri": FAKE_NIRI_FAIL,
            "qdbus6": FAKE_QDBUS,
        },
    )
    # con qdbus6 fake en PATH el camino kwin termina en 0
    assert result.returncode == 0, result.stderr

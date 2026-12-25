"""Launcher de la shell: la escala elegida llega a QT_SCALE_FACTOR.

La escala es una variable de entorno del proceso, así que el lanzador la lee
de ``~/.config/caparazon/scale`` y sólo deja pasar valores conocidos.
"""

from __future__ import annotations

import os
import socket
import subprocess
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
LAUNCHER = REPOSITORY_ROOT / "scripts" / "caparazon-shell"


def bind_socket(path: Path) -> None:
    if path.exists():
        return
    server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    try:
        server.bind(str(path))
    finally:
        server.close()


def launch(tmp_path: Path, scale_text: str | None) -> subprocess.CompletedProcess[str]:
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir(exist_ok=True)
    stub = bin_dir / "quickshell"
    stub.write_text('#!/bin/sh\nprintf "%s|%s\\n" "$QT_SCALE_FACTOR" "$*"\n', encoding="utf-8")
    stub.chmod(0o755)

    runtime = tmp_path / "runtime"
    runtime.mkdir(exist_ok=True)
    bind_socket(runtime / "wayland-test")

    config_dir = tmp_path / "config"
    if scale_text is not None:
        (config_dir / "caparazon").mkdir(parents=True, exist_ok=True)
        (config_dir / "caparazon" / "scale.env").write_text(
            scale_text, encoding="utf-8"
        )

    environment = {
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "XDG_CONFIG_HOME": str(config_dir),
        "XDG_RUNTIME_DIR": str(runtime),
        "WAYLAND_DISPLAY": "wayland-test",
        "DISPLAY": ":99",
    }
    return subprocess.run(
        [str(LAUNCHER)], env=environment, capture_output=True, text=True, check=True
    )


def test_the_launcher_forwards_the_chosen_scale(tmp_path: Path) -> None:
    result = launch(tmp_path, "QT_SCALE_FACTOR=1.5\n")

    assert result.stdout.startswith("1.5|")
    assert f"-p {REPOSITORY_ROOT} -d" in result.stdout


def test_the_launcher_forwards_the_intermediate_scales(tmp_path: Path) -> None:
    for scale in ("0.8", "0.9"):
        result = launch(tmp_path, f"QT_SCALE_FACTOR={scale}\n")

        assert result.stdout.startswith(f"{scale}|")


def test_the_launcher_defaults_to_one_without_a_file(tmp_path: Path) -> None:
    assert launch(tmp_path, None).stdout.startswith("1|")


def test_the_launcher_rejects_unknown_scales(tmp_path: Path) -> None:
    assert launch(tmp_path, "QT_SCALE_FACTOR=9\n").stdout.startswith("1|")
    assert launch(tmp_path, "basura\n").stdout.startswith("1|")


def test_the_launcher_is_executable() -> None:
    assert os.access(LAUNCHER, os.X_OK)


def test_the_launcher_aborts_without_wayland_socket(tmp_path: Path) -> None:
    """Si caduca la espera, salir con error y no lanzar Quickshell en bucle."""
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    marker = tmp_path / "quickshell-launched"
    stub = bin_dir / "quickshell"
    stub.write_text(f'#!/bin/sh\ntouch "{marker}"\n', encoding="utf-8")
    stub.chmod(0o755)
    systemctl = bin_dir / "systemctl"
    systemctl.write_text("#!/bin/sh\nexit 1\n", encoding="utf-8")
    systemctl.chmod(0o755)
    runtime = tmp_path / "runtime"
    runtime.mkdir()
    environment = {
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "XDG_CONFIG_HOME": str(tmp_path / "config"),
        "XDG_RUNTIME_DIR": str(runtime),
        "WAYLAND_DISPLAY": "wayland-inexistente",
        "CAPARAZON_WAYLAND_TIMEOUT": "1",
    }
    result = subprocess.run(  # noqa: S603
        [str(LAUNCHER)],
        env=environment,
        capture_output=True,
        text=True,
        timeout=10,
        check=False,
    )

    assert result.returncode != 0
    assert "wayland" in result.stderr.lower()
    assert not marker.exists()


def test_the_launcher_aborts_when_no_display_is_announced(tmp_path: Path) -> None:
    """Sin WAYLAND_DISPLAY ni DISPLAY tampoco debe arrancar Quickshell."""
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    marker = tmp_path / "quickshell-launched"
    stub = bin_dir / "quickshell"
    stub.write_text(f'#!/bin/sh\ntouch "{marker}"\n', encoding="utf-8")
    stub.chmod(0o755)
    systemctl = bin_dir / "systemctl"
    systemctl.write_text("#!/bin/sh\nexit 1\n", encoding="utf-8")
    systemctl.chmod(0o755)
    runtime = tmp_path / "runtime"
    runtime.mkdir()
    environment = {
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "XDG_CONFIG_HOME": str(tmp_path / "config"),
        "XDG_RUNTIME_DIR": str(runtime),
        "CAPARAZON_WAYLAND_TIMEOUT": "1",
    }
    result = subprocess.run(  # noqa: S603
        [str(LAUNCHER)],
        env=environment,
        capture_output=True,
        text=True,
        timeout=10,
        check=False,
    )

    assert result.returncode != 0
    assert "wayland" in result.stderr.lower()
    assert not marker.exists()


def test_the_launcher_is_posix_sh_compatible(tmp_path: Path) -> None:
    result = subprocess.run(  # noqa: S603
        ["sh", "-n", str(LAUNCHER)],
        capture_output=True,
        text=True,
        timeout=10,
        check=False,
    )
    assert result.returncode == 0, result.stderr

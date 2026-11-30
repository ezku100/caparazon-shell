"""El lanzador exporta NIRI_SOCKET: sin él la shell se creería en KDE.

El servicio de systemd puede arrancar antes de que la sesión de niri importe
NIRI_SOCKET en el entorno del gestor. Entonces el proceso de Quickshell
arranca sin esa variable, el CLI responde como si la sesión fuera de KDE y la
barra se queda sin escritorios ni monitor principal. El lanzador la busca en el
runtime dir, que es donde niri deja su socket.
"""

from __future__ import annotations

import socket
import subprocess
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
LAUNCHER = REPOSITORY_ROOT / "scripts" / "caparazon-shell"


def bind_socket(path: Path) -> None:
    """Un socket Unix de verdad: el lanzador mira que sea socket, no fichero."""
    server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    server.bind(str(path))
    server.close()


def launch(tmp_path: Path, runtime: Path) -> subprocess.CompletedProcess[str]:
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir(exist_ok=True)
    stub = bin_dir / "quickshell"
    stub.write_text('#!/bin/sh\nprintf "%s\\n" "${NIRI_SOCKET:-}"\n', encoding="utf-8")
    stub.chmod(0o755)

    environment = {
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "XDG_RUNTIME_DIR": str(runtime),
        "WAYLAND_DISPLAY": "wayland-1",
    }
    return subprocess.run(
        [str(LAUNCHER)], env=environment, capture_output=True, text=True, check=True
    )


def test_the_launcher_exports_the_niri_socket_it_finds(tmp_path: Path) -> None:
    runtime = tmp_path / "runtime"
    runtime.mkdir()
    niri_socket = runtime / "niri.wayland-1.123.sock"
    bind_socket(niri_socket)
    bind_socket(runtime / "wayland-1")

    result = launch(tmp_path, runtime)

    assert result.stdout.strip() == str(niri_socket)


def test_the_launcher_keeps_the_socket_from_the_environment(tmp_path: Path) -> None:
    runtime = tmp_path / "runtime"
    runtime.mkdir()
    niri_socket = runtime / "niri.wayland-1.123.sock"
    bind_socket(niri_socket)
    bind_socket(runtime / "wayland-1")

    bin_dir = tmp_path / "bin"
    bin_dir.mkdir(exist_ok=True)
    stub = bin_dir / "quickshell"
    stub.write_text('#!/bin/sh\nprintf "%s\\n" "${NIRI_SOCKET:-}"\n', encoding="utf-8")
    stub.chmod(0o755)

    environment = {
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "XDG_RUNTIME_DIR": str(runtime),
        "WAYLAND_DISPLAY": "wayland-1",
        "NIRI_SOCKET": "/run/user/1000/niri.wayland-1.999.sock",
    }
    result = subprocess.run(
        [str(LAUNCHER)], env=environment, capture_output=True, text=True, check=True
    )

    assert result.stdout.strip() == "/run/user/1000/niri.wayland-1.999.sock"

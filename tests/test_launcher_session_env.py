"""El lanzador exporta XDG_SESSION_TYPE: sin él las apps Electron no abren.

El servicio de systemd arranca con un entorno mínimo: no hereda ni DISPLAY ni
XDG_SESSION_TYPE del compositor. Las apps que el menú lanza heredan ese
entorno, y Electron, sin XDG_SESSION_TYPE, cae a la plataforma X11 y muere con
"Missing X server or $DISPLAY". Lo mismo pasa con GTK, que avisa "cannot open
display". El lanzador ya resuelve a mano WAYLAND_DISPLAY y NIRI_SOCKET por el
mismo motivo; aquí le toca el tipo de sesión.

Con XDG_SESSION_TYPE=wayland, Electron elige Wayland y arranca. Y si la
sesión es X11 (KDE), hace falta DISPLAY: sin las dos, tampoco funciona.
"""

from __future__ import annotations

import os
import socket
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
LAUNCHER = REPOSITORY_ROOT / "scripts" / "caparazon-shell"


def real_xauthority() -> str | None:
    """La ruta del -auth del Xwayland real de la máquina, si hay."""
    for cl in Path("/proc").glob("[0-9]*/cmdline"):
        try:
            args = cl.read_bytes().decode("utf-8", "replace").split("\0")
        except OSError:
            continue
        if not any("Xwayland" in a for a in args):
            continue
        for i, a in enumerate(args):
            if a == "-auth" and i + 1 < len(args) and Path(args[i + 1]).is_file():
                return args[i + 1]
    return None


def bind_socket(path: Path) -> None:
    server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    server.bind(str(path))
    server.close()


def stub_quickshell(tmp_path: Path, output: str) -> Path:
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir(exist_ok=True)
    stub = bin_dir / "quickshell"
    stub.write_text(output, encoding="utf-8")
    stub.chmod(0o755)
    return bin_dir


def launch(tmp_path: Path, runtime: Path, environment: dict[str, str]) -> str:
    result = subprocess.run(
        [str(LAUNCHER)], env=environment, capture_output=True, text=True, check=True
    )
    return result.stdout.strip()


def test_the_launcher_exports_a_wayland_session_type(tmp_path: Path) -> None:
    """Sin tipo de sesión, Electron busca un servidor X y no arranca."""
    runtime = tmp_path / "runtime"
    runtime.mkdir()
    bind_socket(runtime / "wayland-1")

    bin_dir = stub_quickshell(
        tmp_path, '#!/bin/sh\nprintf "%s\\n" "${XDG_SESSION_TYPE:-}"\n'
    )
    environment = {
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "XDG_RUNTIME_DIR": str(runtime),
        "WAYLAND_DISPLAY": "wayland-1",
    }

    assert launch(tmp_path, runtime, environment) == "wayland"


def test_the_launcher_exports_the_current_desktop(tmp_path: Path) -> None:
    """El escritorio actual también hace falta para detectar la sesión."""
    runtime = tmp_path / "runtime"
    runtime.mkdir()
    bind_socket(runtime / "wayland-1")
    bind_socket(runtime / "niri.wayland-1.123.sock")

    bin_dir = stub_quickshell(
        tmp_path, '#!/bin/sh\nprintf "%s\\n" "${XDG_CURRENT_DESKTOP:-}"\n'
    )
    environment = {
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "XDG_RUNTIME_DIR": str(runtime),
        "WAYLAND_DISPLAY": "wayland-1",
    }

    assert launch(tmp_path, runtime, environment) == "niri"


def test_the_launcher_keeps_the_session_type_from_the_environment(
    tmp_path: Path,
) -> None:
    """Si el entorno ya trae el tipo de sesión, no se toca."""
    runtime = tmp_path / "runtime"
    runtime.mkdir()
    bind_socket(runtime / "wayland-1")

    bin_dir = stub_quickshell(
        tmp_path, '#!/bin/sh\nprintf "%s\\n" "${XDG_SESSION_TYPE:-}"\n'
    )
    environment = {
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "XDG_RUNTIME_DIR": str(runtime),
        "WAYLAND_DISPLAY": "wayland-1",
        "XDG_SESSION_TYPE": "x11",
        "XDG_CURRENT_DESKTOP": "KDE",
    }

    assert launch(tmp_path, runtime, environment) == "x11"


def test_the_launcher_exports_the_display_of_an_x11_session(tmp_path: Path) -> None:
    """En una sesión X11 hace falta DISPLAY: sin él tampoco hay pantalla."""
    runtime = tmp_path / "runtime"
    runtime.mkdir()
    bind_socket(runtime / "wayland-1")

    bin_dir = stub_quickshell(
        tmp_path, '#!/bin/sh\nprintf "%s\\n" "${DISPLAY:-}"\n'
    )
    environment = {
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "XDG_RUNTIME_DIR": str(runtime),
        "WAYLAND_DISPLAY": "wayland-1",
        "XDG_SESSION_TYPE": "x11",
        "XDG_CURRENT_DESKTOP": "KDE",
        "DISPLAY": ":0",
    }

    assert launch(tmp_path, runtime, environment) == ":0"


def test_the_launcher_exports_display_for_wayland_with_xwayland(tmp_path: Path) -> None:
    """En Wayland con Xwayland activo, se exporta DISPLAY=:0 para apps X11."""
    runtime = tmp_path / "runtime"
    runtime.mkdir()
    bind_socket(runtime / "wayland-1")

    # El Xwayland real ya tiene socket en /tmp/.X11-unix/X0; el test corre en
    # la misma máquina así que -S lo detecta. No hace falta crear uno falso.
    bin_dir = stub_quickshell(
        tmp_path, '#!/bin/sh\nprintf "%s\\n" "${DISPLAY:-}"\n'
    )
    environment = {
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "XDG_RUNTIME_DIR": str(runtime),
        "WAYLAND_DISPLAY": "wayland-1",
        # Sin XDG_SESSION_TYPE: el lanzador lo infiere como wayland
        # Sin DISPLAY: debe exportarlo al detectar Xwayland
    }

    assert launch(tmp_path, runtime, environment) == ":0"


def test_the_launcher_exports_xauthority_for_x11_apps(tmp_path: Path) -> None:
    """Sin XAUTHORITY en el entorno (bajo systemd no se hereda en todas
    las distros), el lanzador la reconstruye: el -auth del Xwayland real
    o el primer xauth* legible del runtime dir. Sin ella las apps X11
    lanzadas desde la shell mueren con "Authorization required"."""
    runtime = tmp_path / "runtime"
    runtime.mkdir()
    bind_socket(runtime / "wayland-1")
    fake_auth = runtime / "xauth_FAKE"
    fake_auth.write_text("cookie", encoding="utf-8")

    bin_dir = stub_quickshell(
        tmp_path, '#!/bin/sh\nprintf "%s\\n" "${XAUTHORITY:-}"\n'
    )
    environment = {
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "XDG_RUNTIME_DIR": str(runtime),
        "WAYLAND_DISPLAY": "wayland-1",
        # Sin XAUTHORITY: es el escenario roto de CachyOS.
    }

    value = launch(tmp_path, runtime, environment)
    real = real_xauthority()
    if real is not None:
        assert value == real, "debe ganar el -auth del Xwayland real"
    elif not Path("/tmp/.X11-unix/X0").exists():
        pytest.skip("sin Xwayland en la máquina: el lanzador no exporta nada")
    else:
        assert value == str(fake_auth), "sin Xwayland se usa el respaldo"
    assert os.access(value, os.R_OK)


def test_the_launcher_keeps_a_readable_xauthority(tmp_path: Path) -> None:
    """Una autoridad ya presente y legible no se pisa."""
    runtime = tmp_path / "runtime"
    runtime.mkdir()
    bind_socket(runtime / "wayland-1")
    held = tmp_path / "xauth_PROPIO"
    held.write_text("cookie", encoding="utf-8")

    bin_dir = stub_quickshell(
        tmp_path, '#!/bin/sh\nprintf "%s\\n" "${XAUTHORITY:-}"\n'
    )
    environment = {
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "XDG_RUNTIME_DIR": str(runtime),
        "WAYLAND_DISPLAY": "wayland-1",
        "XAUTHORITY": str(held),
    }

    assert launch(tmp_path, runtime, environment) == str(held)


def test_the_launcher_uses_the_basic_render_loop(tmp_path: Path) -> None:
    """El bucle básico evita el hilo de render por ventana sin perder OpenGL."""
    runtime = tmp_path / "runtime"
    runtime.mkdir()
    bind_socket(runtime / "wayland-1")

    bin_dir = stub_quickshell(
        tmp_path, '#!/bin/sh\nprintf "%s\\n" "${QSG_RENDER_LOOP:-}"\n'
    )
    environment = {
        "PATH": f"{bin_dir}:/usr/bin:/bin",
        "HOME": str(tmp_path),
        "XDG_RUNTIME_DIR": str(runtime),
        "WAYLAND_DISPLAY": "wayland-1",
    }

    assert launch(tmp_path, runtime, environment) == "basic"

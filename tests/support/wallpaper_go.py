"""Compila y localiza los binarios Go de wallpapers para los tests.

Los tests nunca tocan el host: la compilación usa una caché temporal en
/tmp/opencode y directorios de salida aislados por proceso de pytest.
"""

from __future__ import annotations

import os
import shutil
import subprocess
import tempfile
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[2]
BACKEND_DIR = REPOSITORY_ROOT / "backend"
BINARIES = ("caparazon-wallpaper", "caparazon-kde-wallpaper")

_BIN_DIR: Path | None = None


def _go_binary() -> str:
    explicit = os.environ.get("GO", "")
    if explicit:
        return explicit
    local = Path("/tmp/opencode/go/bin/go")
    if local.is_file() and os.access(local, os.X_OK):
        return str(local)
    found = shutil.which("go")
    if found:
        return found
    raise RuntimeError("falta Go para compilar el backend de wallpapers")


def _build_dir() -> Path:
    global _BIN_DIR
    if _BIN_DIR is not None:
        return _BIN_DIR
    base = Path("/tmp/opencode")
    parent = str(base if base.is_dir() else None)
    out = Path(tempfile.mkdtemp(prefix="caparazon-wallpaper-go-", dir=parent))
    env = os.environ.copy()
    env["GOCACHE"] = "/tmp/opencode/go-build-cache"
    env["GOMODCACHE"] = "/tmp/opencode/go-modcache"
    go = _go_binary()
    for name in BINARIES:
        target = out / name
        result = subprocess.run(
            [go, "build", "-trimpath", "-o", str(target), f"./cmd/{name}"],
            cwd=BACKEND_DIR,
            env=env,
            capture_output=True,
            text=True,
            timeout=120,
            check=False,
        )
        if result.returncode != 0:
            raise RuntimeError(
                f"no se pudo compilar {name}: {result.stderr or result.stdout}"
            )
    _BIN_DIR = out
    return out


def binary(name: str) -> Path:
    if name not in BINARIES:
        raise ValueError(f"binario desconocido: {name}")
    return _build_dir() / name

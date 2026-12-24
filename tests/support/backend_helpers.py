"""Utilidades para compilar y ejecutar los binarios Go del backend en tests."""

from __future__ import annotations

import os
import shutil
import subprocess
import tempfile
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[2]
BACKEND_ROOT = REPOSITORY_ROOT / "backend"


def go_binary() -> str:
    """Devuelve el go disponible (preferencia local /tmp/opencode)."""
    candidate = Path("/tmp/opencode/go/bin/go")
    if candidate.is_file() and os.access(candidate, os.X_OK):
        return str(candidate)
    found = shutil.which("go")
    if found is None:
        raise RuntimeError("falta Go para compilar el backend")
    return found


def build_backend(name: str, outdir: Path) -> Path:
    """Compila backend/cmd/<name> en outdir y devuelve su ruta."""
    outdir.mkdir(parents=True, exist_ok=True)
    target = outdir / name
    env = dict(os.environ)
    cache = Path("/tmp/opencode/go-build")
    try:
        cache.mkdir(parents=True, exist_ok=True)
    except OSError:
        cache = outdir / ".gocache"
        cache.mkdir(parents=True, exist_ok=True)
    env["GOCACHE"] = str(cache)
    env.setdefault("GOPATH", str(outdir / "gopath"))
    result = subprocess.run(
        [
            go_binary(),
            "build",
            "-trimpath",
            "-o",
            str(target),
            f"./cmd/{name}",
        ],
        cwd=BACKEND_ROOT,
        env=env,
        capture_output=True,
        text=True,
        check=False,
        timeout=120,
    )
    assert result.returncode == 0, result.stderr
    return target


_SHARED_BACKEND_DIR: Path | None = None


def shared_backend_dir() -> Path:
    """Compila todo el backend una vez por proceso y reutiliza el resultado."""
    global _SHARED_BACKEND_DIR
    if _SHARED_BACKEND_DIR is not None and _SHARED_BACKEND_DIR.is_dir():
        return _SHARED_BACKEND_DIR
    base = Path("/tmp/opencode")
    parent = str(base if base.is_dir() else None)
    outdir = Path(tempfile.mkdtemp(prefix="caparazon-backend-shared-", dir=parent))
    env = dict(os.environ)
    cache = Path("/tmp/opencode/go-build")
    try:
        cache.mkdir(parents=True, exist_ok=True)
    except OSError:
        cache = outdir / ".gocache"
        cache.mkdir(parents=True, exist_ok=True)
    env["GOCACHE"] = str(cache)
    env["CGO_ENABLED"] = "0"
    env["GO"] = go_binary()
    result = subprocess.run(
        ["sh", str(REPOSITORY_ROOT / "scripts" / "build-backend.sh"), str(outdir)],
        cwd=REPOSITORY_ROOT,
        env=env,
        capture_output=True,
        text=True,
        check=False,
        timeout=240,
    )
    assert result.returncode == 0, result.stderr or result.stdout
    _SHARED_BACKEND_DIR = outdir
    return outdir
